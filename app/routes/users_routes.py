from fastapi import APIRouter, Request, HTTPException
from fastapi.responses import JSONResponse
import uuid, datetime
from passlib.context import CryptContext
from app.database.db import get_connection
from starlette.concurrency import run_in_threadpool

router = APIRouter()

# passlib context for bcrypt
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")


def hash_password(password: str) -> str:
    return pwd_context.hash(password)


def verify_password(plain: str, hashed: str) -> bool:
    return pwd_context.verify(plain, hashed)


@router.post("/register")
async def register(request: Request):
    payload = await request.json()
    email = payload.get("email")
    password = payload.get("password")
    full_name = payload.get("full_name", "")
    if not email or not password:
        raise HTTPException(status_code=400, detail="email and password required")
    pw_hash = hash_password(password)
    now = datetime.datetime.utcnow().isoformat()

    def db_insert():
        conn = get_connection()
        cur = conn.cursor()
        try:
            cur.execute(
                "INSERT INTO users (email, password_hash, full_name, created_at) VALUES (?, ?, ?, ?)",
                (email, pw_hash, full_name, now),
            )
            conn.commit()
        finally:
            conn.close()

    try:
        await run_in_threadpool(db_insert)
    except Exception as e:
        raise HTTPException(status_code=400, detail={"error": "could not create user", "detail": str(e)})
    return JSONResponse({"status": "registered"})


@router.post("/login")
async def login(request: Request):
    payload = await request.json()
    email = payload.get("email")
    password = payload.get("password")
    if not email or not password:
        raise HTTPException(status_code=400, detail="email and password required")

    def db_fetch_user(email_param: str):
        conn = get_connection()
        cur = conn.cursor()
        try:
            cur.execute("SELECT id, password_hash FROM users WHERE email = ?", (email_param,))
            return cur.fetchone()
        finally:
            conn.close()

    row = await run_in_threadpool(db_fetch_user, email)
    if not row:
        raise HTTPException(status_code=401, detail="Invalid credentials")
    user_id = row[0]
    pw_hash = row[1]
    if not verify_password(password, pw_hash):
        raise HTTPException(status_code=401, detail="Invalid credentials")

    # Create a simple session token (not JWT) — production: use JWT/OAuth
    token = str(uuid.uuid4())

    def db_update_token(user_id_param: int, token_param: str):
        conn = get_connection()
        cur = conn.cursor()
        try:
            cur.execute("UPDATE users SET session_token = ? WHERE id = ?", (token_param, user_id_param))
            conn.commit()
        finally:
            conn.close()

    try:
        await run_in_threadpool(db_update_token, user_id, token)
    except Exception:
        # don't fail login if token persistence fails
        pass
    return JSONResponse({"status": "ok", "user_id": user_id, "token": token})
