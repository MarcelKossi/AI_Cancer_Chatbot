"""
Unified symptom extraction, scoring, and analysis
Compatible with dictionary-based YAML (symptoms_data.yaml)
"""

from __future__ import annotations
import os
import re
import yaml
from functools import lru_cache
from typing import List, Dict, Any, Set

SYM_PATH = os.path.join(os.path.dirname(__file__), "symptoms_data.yaml")


# ============================================================
# Load YAML once and cache it
# ============================================================
@lru_cache(maxsize=1)
def load_symptoms_data() -> Dict[str, Any]:
    if not os.path.exists(SYM_PATH):
        raise FileNotFoundError(f"symptoms data missing: {SYM_PATH}")

    with open(SYM_PATH, "r", encoding="utf-8") as f:
        data = yaml.safe_load(f)

    symptoms = data.get("symptoms", {})
    cancers = data.get("cancers", {})

    # Preprocess synonyms
    for sid, s in symptoms.items():
        syns = s.get("synonyms", [])
        symptoms[sid]["_synonyms_norm"] = [
                                              s.get("name", "").lower()
                                          ] + [str(x).lower() for x in syns]

    # Build reverse map: symptom → cancers
    symptom_to_cancers: Dict[str, Set[str]] = {}
    cancer_weight_sums: Dict[str, float] = {}

    for cid, c in cancers.items():
        total = 0.0
        for sid in c.get("symptoms", []):
            w = float(symptoms.get(sid, {}).get("weight", 0.0))
            total += w
            symptom_to_cancers.setdefault(sid, set()).add(cid)
        cancer_weight_sums[cid] = total

    data["_symptom_to_cancers"] = symptom_to_cancers
    data["_cancer_weight_sums"] = cancer_weight_sums

    return data


# ============================================================
# Helpers
# ============================================================
def _normalize_text(text: str) -> str:
    if not text:
        return ""
    t = text.lower()
    t = re.sub(r"[.,;:!?()\[\]\"]+", " ", t)
    t = re.sub(r"[-_/\\]+", " ", t)
    return t


# ============================================================
# Extract symptoms from free text
# ============================================================
def extract_symptoms_from_text(text: str) -> List[str]:
    data = load_symptoms_data()
    symptoms = data["symptoms"]
    text_norm = _normalize_text(text)

    found = []
    pairs = []

    # Build list of (id, synonym) pairs sorted by length (longest first)
    for sid, s in symptoms.items():
        for syn in s.get("_synonyms_norm", []):
            pairs.append((sid, syn))

    pairs.sort(key=lambda x: -len(x[1]))

    for sid, syn in pairs:
        pattern = r"\b" + re.escape(syn) + r"\b"
        if re.search(pattern, text_norm):
            if sid not in found:
                found.append(sid)

    return found


# ============================================================
# Score symptoms
# ============================================================
def score_symptoms_from_text(text: str) -> Dict[str, Any]:
    data = load_symptoms_data()
    symptoms = data["symptoms"]

    matched = extract_symptoms_from_text(text)
    scores = {sid: float(symptoms[sid].get("weight", 0.0)) for sid in matched}

    return {"matched": matched, "scores": scores}


# ============================================================
# Combined risk computation
# ============================================================
def compute_risk_scores_from_symptoms(symptom_ids: List[str]) -> Dict[str, Any]:
    data = load_symptoms_data()
    symptoms = data["symptoms"]
    cancers = data["cancers"]
    totals = data["_cancer_weight_sums"]

    result = {}

    sset = set(symptom_ids)

    for cid, c in cancers.items():
        c_sids = c.get("symptoms", [])
        matched = [s for s in c_sids if s in sset]

        matched_weight = sum(
            float(symptoms[s].get("weight", 0.0)) for s in matched
        )

        total = totals.get(cid, 0.0)
        score = matched_weight / total if total > 0 else 0.0

        label = "High" if score >= 0.6 else "Medium" if score >= 0.25 else "Low"

        result[cid] = {
            "score": round(score, 3),
            "label": label,
            "matched": matched
        }

    return result


# ============================================================
# Rules engine (emergency detection)
# ============================================================
def analyze_message_with_rules(formatted_answers: List[Dict[str, Any]]) -> Any:
    data = load_symptoms_data()
    symptoms = data["symptoms"]

    # Extract from all user answers
    full_text = " ".join(str(a.get("answer", "")) for a in formatted_answers)
    matched = extract_symptoms_from_text(full_text)

    # If any symptom has urgency=True, trigger emergency
    for sid in matched:
        if symptoms.get(sid, {}).get("urgency"):
            cancers = data["_symptom_to_cancers"].get(sid, set())
            if cancers:
                return f"EMERGENCY_{sorted(list(cancers))[0].upper()}"
            return "EMERGENCY"

    return None
