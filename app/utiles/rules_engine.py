import yaml
from typing import List, Dict, Any


def evaluate_rules_from_yaml(rules_path: str, session_answers: List[Dict[str, Any]]):
    """
    Minimal rules engine:
    - rules YAML format:
      rules:
        - id: bleeding_massive
          action: EMERGENCY
          conditions:
            - question_id: bleeding_detail
              field: value
              equals: massive
    - session_answers: list of {question_id, answer}
    Returns action (string) or None
    """
    try:
        with open(rules_path, "r", encoding="utf-8") as f:
            data = yaml.safe_load(f) or {}
    except Exception:
        return None

    rules = data.get("rules", [])
    # normalize answers to dict for quick lookup
    answers_map = {}
    for a in session_answers:
        qid = a.get("question_id")
        ans = a.get("answer") or {}
        answers_map.setdefault(qid, []).append(ans)

    for r in rules:
        conds = r.get("conditions", [])
        ok = True
        for c in conds:
            qid = c.get("question_id")
            field = c.get("field")
            eq = c.get("equals")
            found = False
            for ans in answers_map.get(qid, []):
                # ans may be dict or simple value
                if field is None:
                    # compare whole answer
                    if ans == eq:
                        found = True
                        break
                else:
                    # treat ans as dict-like
                    val = None
                    if isinstance(ans, dict):
                        val = ans.get(field)
                    elif isinstance(ans, list):
                        # skip
                        val = None
                    else:
                        val = ans
                    if val == eq:
                        found = True
                        break
            if not found:
                ok = False
                break
        if ok:
            return r.get("action")
    return None
