import yaml, os, re
from typing import List, Dict, Any
from app.core.config import RULES_PATH
from app.utiles.rules_engine import evaluate_rules_from_yaml

BASE_DIR = os.path.dirname(__file__)

def load_symptom_definitions(path=None):
    p = path or os.path.join(BASE_DIR, "symptoms_data.yaml")
    try:
        with open(p, "r", encoding="utf-8") as f:
            return yaml.safe_load(f) or {"symptoms": []}
    except Exception:
        return {"symptoms": []}

SYMPTOM_DEFS = load_symptom_definitions()

def extract_tokens(text: str) -> List[str]:
    text = text.lower()
    return re.findall(r"\w+", text)

def score_symptoms_from_text(text: str) -> Dict[str, Any]:
    tokens = extract_tokens(text)
    scores = {}
    matches = []
    for s in SYMPTOM_DEFS.get("symptoms", []):
        kws = s.get("keywords", [])
        match_count = sum(1 for k in kws if any(k in t for t in tokens))
        if match_count > 0:
            scores[s["id"]] = match_count
            matches.append({"id": s["id"], "hint": s.get("severity_hint")})
    risk = min(1.0, sum(scores.values()) / (len(SYMPTOM_DEFS.get("symptoms", [])) + 1))
    return {"scores": scores, "matches": matches, "risk_estimate": risk}

def analyze_message_with_rules(session_answers: List[Dict[str, Any]]):
    action = evaluate_rules_from_yaml(RULES_PATH, session_answers)
    return action
