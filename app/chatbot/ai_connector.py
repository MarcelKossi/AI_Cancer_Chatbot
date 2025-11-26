# app/chatbot/ai_connector.py

import os
import logging
from typing import Any, Dict, List, Optional

logger = logging.getLogger(__name__)

_tf = None
_model = None
_model_loaded = False

# Correct paths
KERAS_H5 = "app/chatbot/saved_models/multimodal_cancer_predictor.h5"


def _try_imports():
    """Lazy import TensorFlow."""
    global _tf
    if _tf is None:
        try:
            import tensorflow as tf
            _tf = tf
        except Exception as e:
            logger.warning("TensorFlow import failed: %s", e)
            _tf = None


# ============================================================
#  FIXED MODEL LOADING — loads ONLY the .h5 file
# ============================================================

def load_model() -> bool:
    """Load the .h5 Keras model properly and only once."""
    global _model_loaded, _model
    if _model_loaded:
        return True

    _try_imports()
    if _tf is None:
        logger.warning("TensorFlow not available; cannot load model.")
        return False

    # Force .h5 loading ONLY
    if os.path.exists(KERAS_H5):
        try:
            _model = _tf.keras.models.load_model(KERAS_H5)
            _model_loaded = True
            logger.info("Loaded Keras .h5 model successfully from: %s", KERAS_H5)
            return True
        except Exception as e:
            logger.exception("Failed loading Keras .h5 model: %s", e)
            _model_loaded = False
            return False

    logger.warning("Keras .h5 model was NOT found. Using fallback.")
    _model_loaded = False
    return False


# ============================================================
#  PREDICT FROM FEATURES
# ============================================================

def model_predict_from_features(features: List[float]) -> Dict[str, Any]:
    """Run prediction from numeric features."""
    global _model, _tf
    if not _model:
        raise RuntimeError("Model not loaded")

    import numpy as np
    x = np.array([features], dtype=float)

    try:
        preds = _model.predict(x)
    except Exception:
        result = _model(x)
        preds = result.numpy() if hasattr(result, "numpy") else result

    proba = float(preds[0].item()) if hasattr(preds[0], "item") else float(preds[0])

    return {
        "risk_score": proba,
        "risk_label": (
            "High" if proba >= 0.7 else
            "Medium" if proba >= 0.4 else
            "Low"
        )
    }


def predict(features_or_text):
    """Unified predict: backend only uses numeric features."""
    if isinstance(features_or_text, (list, tuple)):
        return model_predict_from_features(features_or_text)

    raise ValueError("Prediction must use numeric features list")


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