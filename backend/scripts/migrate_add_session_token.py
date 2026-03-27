"""
Safe migration script to add `session_token` column to the users table if it doesn't exist.
Run this script from project root with the project's python (venv):

(venv) C:\> python scripts/migrate_add_session_token.py

"""
import sqlite3
from app.core.config import DB_PATH

def ensure_column():
    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()
    cur.execute("PRAGMA table_info(users)")
    cols = [r[1] for r in cur.fetchall()]
    if 'session_token' in cols:
        print('session_token column already present')
    else:
        print('Adding session_token column...')
        cur.execute("ALTER TABLE users ADD COLUMN session_token TEXT")
        conn.commit()
        print('Done')
    conn.close()

if __name__ == '__main__':
    ensure_column()
