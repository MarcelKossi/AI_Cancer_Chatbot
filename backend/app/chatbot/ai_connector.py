import os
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
