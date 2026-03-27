from typing import List, Any
import random

def predict_from_features(features: List[float]):
    """
    Simulate a model prediction. Accepts list of numeric features and returns
    a dict with risk_score, risk_label, explanation.
    """
    score = sum([float(x) for x in features]) / (len(features) + 1.0)
    proba = min(0.99, max(0.01, (score / 10.0) + random.uniform(-0.05, 0.05)))
    label = "High" if proba >= 0.7 else ("Medium" if proba >= 0.4 else "Low")
    explanation = {f"f{i}": round(float(v)/10.0, 3) for i,v in enumerate(features)}
    return {"risk_score": proba, "risk_label": label, "explanation": explanation}
