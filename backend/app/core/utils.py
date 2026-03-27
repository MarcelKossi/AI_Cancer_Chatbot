import json
import html
from typing import Any

def safe_json_load(path: str):
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return None

def sanitize_text(s: str) -> str:
    """Basic sanitization to reduce risk of injection in logs/DB."""
    if not isinstance(s, str):
        return s
    s = s.strip()
    s = html.escape(s)
    # limit length
    max_len = 2000
    if len(s) > max_len:
        s = s[:max_len]
    return s
