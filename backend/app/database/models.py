from app.database.db import get_connection
import json, datetime

def create_session(session_id: str, user_id: int = None):
    now = datetime.datetime.utcnow().isoformat()
    conn = get_connection()
    cur = conn.cursor()
    cur.execute("INSERT OR REPLACE INTO sessions (session_id, user_id, started_at, status) VALUES (?, ?, ?, ?)",
                (session_id, user_id, now, "active"))
    conn.commit()
    conn.close()

def save_answer(session_id: str, question_id: str, answer: dict, raw_text: str = None):
    now = datetime.datetime.utcnow().isoformat()
    conn = get_connection()
    cur = conn.cursor()
    cur.execute("INSERT INTO symptom_answers (session_id, question_id, answer_json, raw_text, created_at) VALUES (?, ?, ?, ?, ?)",
                (session_id, question_id, json.dumps(answer), raw_text, now))
    conn.commit()
    conn.close()

def fetch_answers(session_id: str):
    conn = get_connection()
    cur = conn.cursor()
    cur.execute("SELECT question_id, answer_json, raw_text, created_at FROM symptom_answers WHERE session_id = ? ORDER BY id ASC",
                (session_id,))
    rows = cur.fetchall()
    res = []
    for r in rows:
        res.append({
            "question_id": r["question_id"],
            "answer_json": json.loads(r["answer_json"]) if r["answer_json"] else None,
            "raw_text": r["raw_text"],
            "created_at": r["created_at"]
        })
    conn.close()
    return res

def get_session_owner(session_id: str) -> str:
    """Retourne le user_id propriétaire de la session, ou None si la session n'existe pas."""
    conn = get_connection()
    cur = conn.cursor()
    cur.execute("SELECT user_id FROM sessions WHERE session_id = ?", (session_id,))
    row = cur.fetchone()
    conn.close()
    return row[0] if row else None

def delete_session(session_id: str):
    conn = get_connection()
    cur = conn.cursor()
    cur.execute("DELETE FROM symptom_answers WHERE session_id = ?", (session_id,))
    cur.execute("DELETE FROM sessions WHERE session_id = ?", (session_id,))
    conn.commit()
    conn.close()


def create_alert(user_id: int, session_id: str, alert_level: str, message: str):
    now = datetime.datetime.utcnow().isoformat()
    conn = get_connection()
    cur = conn.cursor()
    cur.execute("INSERT INTO alerts (user_id, session_id, alert_level, message, notified, created_at) VALUES (?, ?, ?, ?, ?, ?)",
                (user_id, session_id, alert_level, message, 0, now))
    conn.commit()
    conn.close()
