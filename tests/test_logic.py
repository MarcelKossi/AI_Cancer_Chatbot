import os

import app.chatbot.logic as logic


def test_extract_and_score_simple():
    text = "I noticed a lump in my breast and some nipple discharge recently."
    matched = logic.extract_symptoms_from_text(text)
    assert isinstance(matched, list)
    # at least one breast-related symptom should be detected
    assert "breast_lump" in matched or "nipple_discharge" in matched

    scored = logic.score_symptoms_from_text(text)
    assert "scores" in scored and "matched" in scored
    # ensure weights are present for matched symptoms
    for sid in scored["matched"]:
        assert sid in scored["scores"]


def test_compute_risk_scores_from_text():
    text = "I have a painful lump in my left breast."
    res = logic.compute_risk_scores_from_text(text)
    # breast_cancer entry should exist
    assert "breast_cancer" in res
    bc = res["breast_cancer"]
    assert "score" in bc and bc["score"] >= 0.0
    # small smoke: matched list should be present
    assert isinstance(bc.get("matched", []), list)
