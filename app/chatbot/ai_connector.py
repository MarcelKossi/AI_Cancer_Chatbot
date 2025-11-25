# app/chatbot/ai_connector.py
import os
import logging
from typing import Any, Dict, List, Optional

logger = logging.getLogger(__name__)

# Lazy imports - reduce startup cost if TF not installed
_tf = None
_tokenizer = None
_model = None
_model_loaded = False

# Configure these paths relative to project root
MODEL_DIR = os.getenv("SAVED_MODEL_DIR", "app/chatbot/saved_models")
KERAS_H5 = os.getenv("SAVED_MODEL_H5", "app/chatbot/saved_models/multimodal_cancer_predictor.h5")
TOKENIZER_DIR = os.getenv("TOKENIZER_DIR", "saved_models/tokenizer")

def _try_imports():
    global _tf
    if _tf is None:
        try:
            import tensorflow as tf
            _tf = tf
        except Exception as e:
            logger.warning("TensorFlow import failed: %s", e)
            _tf = None

def load_tokenizer(transformers=None) -> Optional[Any]:
    """Try to load a tokenizer if present (HuggingFace or joblib)."""
    global _tokenizer
    if _tokenizer is not None:
        return _tokenizer
    # HuggingFace tokenizer JSON
    try:
        from transformers import PreTrainedTokenizerFast
        if os.path.exists(os.path.join(TOKENIZER_DIR, "tokenizer.json")):
            _tokenizer = PreTrainedTokenizerFast(tokenizer_file=os.path.join(TOKENIZER_DIR, "tokenizer.json"))
            logger.info("Loaded HF tokenizer from tokenizer.json")
            return _tokenizer
        # try tokenizer saved by HF (vocab + merges)
        _tokenizer = PreTrainedTokenizerFast.from_pretrained(TOKENIZER_DIR)
        logger.info("Loaded HF tokenizer from directory")
        return _tokenizer
    except Exception:
        pass
    # Try joblib/pickle
    try:
        import joblib
        candidate = os.path.join(TOKENIZER_DIR, "tokenizer.pkl")
        if os.path.exists(candidate):
            _tokenizer = joblib.load(candidate)
            logger.info("Loaded tokenizer from tokenizer.pkl")
            return _tokenizer
    except Exception:
        pass
    logger.info("No tokenizer loaded")
    return None

def load_model() -> bool:
    """Idempotent model loader. Returns True if a real model was loaded."""
    global _model_loaded, _model
    if _model_loaded:
        return True
    _try_imports()
    if _tf is None:
        logger.warning("TensorFlow not available; cannot load model.")
        _model_loaded = False
        return False

    # Try SavedModel directory
    if os.path.isdir(MODEL_DIR) and os.listdir(MODEL_DIR):
        try:
            _model = _tf.keras.models.load_model(MODEL_DIR)
            _model_loaded = True
            logger.info("Loaded Keras model from directory: %s", MODEL_DIR)
            return True
        except Exception as e:
            # Try tf.saved_model.load
            try:
                _model = _tf.saved_model.load(MODEL_DIR)
                _model_loaded = True
                logger.info("Loaded TF saved_model from: %s", MODEL_DIR)
                return True
            except Exception as e2:
                logger.exception("Failed loading SavedModel: %s ; %s", e, e2)

    # Try H5
    if os.path.exists(KERAS_H5):
        try:
            _model = _tf.keras.models.load_model(KERAS_H5)
            _model_loaded = True
            logger.info("Loaded Keras model from h5: %s", KERAS_H5)
            return True
        except Exception as e:
            logger.exception("Failed loading Keras h5 model: %s", e)

    logger.warning("No model loaded; will use fallback predictor.")
    _model_loaded = False
    return False

def model_predict_from_features(features: List[float]) -> Dict[str, Any]:
    """
    Use loaded model to predict. Input must be numeric features list or
    the right shape for your model. Adjust preprocessing as needed.
    """
    global _model, _tf
    if not _model:
        raise RuntimeError("Model not loaded")
    # Example: single-sample predict; adapt shape to your model
    import numpy as np
    x = np.array([features], dtype=float)
    # If _model is a saved_model with a callable signature
    try:
        preds = _model.predict(x)
    except Exception:
        # Try calling as function (saved_model)
        result = _model(x)
        preds = result.numpy() if hasattr(result, "numpy") else result
    # Assume model outputs probability for positive class
    proba = float(preds[0].item()) if hasattr(preds[0], "item") else float(preds[0])
    return {"risk_score": proba, "risk_label": ("High" if proba >= 0.7 else ("Medium" if proba >= 0.4 else "Low"))}

def model_predict_from_text(text: str) -> Dict[str, Any]:
    """If your model takes text (tokenizer -> model), implement here."""
    global _tokenizer, _model, _tf
    _tokenizer = _tokenizer or load_tokenizer()
    if not _tokenizer:
        raise RuntimeError("Tokenizer not available for text model")
    # Example for HF tokenizer + Keras model that expects token ids
    # Adjust max_length, return_tensors depending on your model
    try:
        enc = _tokenizer(text, truncation=True, padding="max_length", max_length=128, return_tensors="tf")
        input_ids = enc["input_ids"]
        # If model accepts input_ids only:
        preds = _model.predict(input_ids)
        proba = float(preds[0].item())
        return {"risk_score": proba, "risk_label": ("High" if proba >= 0.7 else ("Medium" if proba >= 0.4 else "Low"))}
    except Exception as e:
        logger.exception("Text prediction failed: %s", e)
        raise

def predict(features_or_text) -> Dict[str, Any]:
    """Unified entry: either numeric features list or raw text."""
    # If list -> features
    if isinstance(features_or_text, (list, tuple)):
        return model_predict_from_features(list(features_or_text))
    # else assume text
    if isinstance(features_or_text, str):
        return model_predict_from_text(features_or_text)
    raise ValueError("Unsupported input to predict()")

def is_loaded() -> bool:
    return bool(_model_loaded)






















'''import os
import joblib, pickle
from app.core.config import MODEL_JOBLIB_PATH, MODEL_PKL_PATH

MODEL = None
MODEL_TYPE = None

def load_model():
    global MODEL, MODEL_TYPE
    if os.path.exists(MODEL_JOBLIB_PATH):
        MODEL = joblib.load(MODEL_JOBLIB_PATH)
        MODEL_TYPE = "joblib"
        return True
    if os.path.exists(MODEL_PKL_PATH):
        with open(MODEL_PKL_PATH, "rb") as f:
            MODEL = pickle.load(f)
        MODEL_TYPE = "pkl"
        return True
    return False

def predict(features):
    """
    Returns probability or prediction depending on model.
    Raises RuntimeError if model not loaded.
    """
    if MODEL is None:
        raise RuntimeError("Model not loaded")
    if hasattr(MODEL, "predict_proba"):
        return MODEL.predict_proba([features])[0][1]
    if hasattr(MODEL, "predict"):
        return MODEL.predict([features])[0]
    raise RuntimeError("Model has no predictable interface")
'''