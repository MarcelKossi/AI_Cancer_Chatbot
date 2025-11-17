"""Symptom extraction, scoring and basic rule analysis for the chatbot.

This module loads `symptoms_data.yaml` (created earlier) and exposes helpers:
- load_symptoms_data()
- score_symptoms_from_text(text)
- extract_symptoms_from_text(text)
- compute_risk_scores_from_text(text)
- extract_symptoms_from_answers(formatted_answers)
- analyze_message_with_rules(formatted_answers)

The implementation uses simple exact/smart phrase matching against synonyms.
It's intentionally conservative (no heavy NLP) so it runs quickly and is explainable.
"""
from __future__ import annotations

import os
import re
import yaml
from functools import lru_cache
from typing import List, Dict, Any, Set

SYM_PATH = os.path.join(os.path.dirname(__file__), "symptoms_data.yaml")


@lru_cache(maxsize=1)
def load_symptoms_data() -> Dict[str, Any]:
    """Load and cache the symptoms_data.yaml file.

    Returns a dict with keys: meta, symptoms, cancers.
    """
    if not os.path.exists(SYM_PATH):
        raise FileNotFoundError(f"symptoms data not found: {SYM_PATH}")
    with open(SYM_PATH, "r", encoding="utf-8") as f:
        data = yaml.safe_load(f)
    # normalize synonyms to lowercase for matching
    for sid, s in (data.get("symptoms") or {}).items():
        syns = s.get("synonyms") or []
        s["_synonyms_norm"] = [str(x).lower() for x in syns] + [s.get("name", "").lower()]
    # precompute reverse map symptom->cancers and weight sums
    cancers = data.get("cancers") or {}
    symptom_to_cancers: Dict[str, Set[str]] = {}
    cancer_weight_sums: Dict[str, float] = {}
    for cid, c in cancers.items():
        sids = c.get("symptoms", [])
        total = 0.0
        for sid in sids:
            sdef = data.get("symptoms", {}).get(sid) or {}
            w = float(sdef.get("weight", 0.0) or 0.0)
            total += w
            symptom_to_cancers.setdefault(sid, set()).add(cid)
        cancer_weight_sums[cid] = total
    data["_symptom_to_cancers"] = symptom_to_cancers
    data["_cancer_weight_sums"] = cancer_weight_sums
    return data


def _normalize_text(text: str) -> str:
    if not text:
        return ""
    text = text.lower()
    # remove punctuation but keep internal apostrophes and hyphens converted to spaces
    text = re.sub(r"[\.,;:\!?()\[\]\"]+", " ", text)
    text = re.sub(r"[-_/\\]+", " ", text)
    return text


def extract_symptoms_from_text(text: str) -> List[str]:
    """Return a list of matched symptom ids from the given free text.

    Matching strategy:
    - Lowercase the text and look for exact phrase matches of any synonym or canonical name.
    - Prioritize longer synonyms by checking them first (to avoid partial collisions).
    """
    data = load_symptoms_data()
    text_norm = _normalize_text(text)
    matched: List[str] = []
    # Build list of (symptom_id, synonym) pairs sorted by synonym length desc
    pairs = []
    for sid, s in (data.get("symptoms") or {}).items():
        for syn in s.get("_synonyms_norm", []):
            pairs.append((sid, syn))
    pairs.sort(key=lambda p: -len(p[1]))
    for sid, syn in pairs:
        # use word-boundary-ish matching to avoid mid-word matches
        pattern = r"\b" + re.escape(syn) + r"\b"
        if re.search(pattern, text_norm):
            if sid not in matched:
                matched.append(sid)
    return matched


def score_symptoms_from_text(text: str) -> Dict[str, Any]:
    """Produce a scoring object used by routes. Returns dict with 'scores' and 'matched'.

    'scores' maps symptom_id -> weight (as defined in YAML).
    """
    data = load_symptoms_data()
    matched = extract_symptoms_from_text(text)
    scores = {}
    for sid in matched:
        sdef = data.get("symptoms", {}).get(sid, {})
        scores[sid] = float(sdef.get("weight", 0.0) or 0.0)
    return {"scores": scores, "matched": matched}


def extract_symptoms_from_answers(formatted_answers: List[Dict[str, Any]]) -> List[str]:
    """Aggregate answers and extract symptom ids found in them."""
    texts = []
    for a in formatted_answers:
        # a is expected to have 'answer' or 'answer_json' fields
        v = a.get("answer") or a.get("answer_json") or a.get("text") or ""
        if isinstance(v, dict):
            # flatten dict values
            v = " ".join(str(x) for x in v.values())
        texts.append(str(v))
    full = " ".join(texts)
    return extract_symptoms_from_text(full)


def compute_risk_scores_from_symptoms(symptom_ids: List[str]) -> Dict[str, Any]:
    """Compute normalized risk scores per cancer based on matched symptom ids.

    Returns mapping cancer_id -> { score: float, label: str, matched: [symptom ids] }
    """
    data = load_symptoms_data()
    cancers = data.get("cancers", {})
    symptom_defs = data.get("symptoms", {})
    result: Dict[str, Any] = {}
    sset = set(symptom_ids)
    for cid, c in cancers.items():
        c_sids = c.get("symptoms", [])
        matched = [s for s in c_sids if s in sset]
        matched_weight = sum(float(symptom_defs.get(sid, {}).get("weight", 0.0) or 0.0) for sid in matched)
        total_weight = float(data.get("_cancer_weight_sums", {}).get(cid) or 0.0)
        score = (matched_weight / total_weight) if total_weight > 0 else 0.0
        # thresholds tuned to fraction of known symptom coverage
        if score >= 0.6:
            label = "High"
        elif score >= 0.25:
            label = "Medium"
        else:
            label = "Low"
        result[cid] = {"score": round(score, 3), "label": label, "matched": matched}
    return result


def compute_risk_scores_from_text(text: str) -> Dict[str, Any]:
    sids = extract_symptoms_from_text(text)
    return compute_risk_scores_from_symptoms(sids)


def analyze_message_with_rules(formatted_answers: List[Dict[str, Any]]) -> Any:
    """Simple rules analysis: if any urgent symptom is present, return an EMERGENCY code.

    Otherwise returns None. This is a lightweight fallback if no external rules engine
    is configured.
    """
    data = load_symptoms_data()
    matched = extract_symptoms_from_answers(formatted_answers)
    for sid in matched:
        sdef = data.get("symptoms", {}).get(sid, {})
        if sdef.get("urgency"):
            # find associated cancers
            cancers = data.get("_symptom_to_cancers", {}).get(sid, set())
            if cancers:
                # return emergency with the first cancer (deterministic order)
                first = sorted(list(cancers))[0]
                return f"EMERGENCY_{first.upper()}"
            return "EMERGENCY"
    return None


if __name__ == "__main__":
    # quick local smoke
    print(load_symptoms_data().get("meta", {}))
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
