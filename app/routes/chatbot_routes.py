
from fastapi import APIRouter, Request, Depends, HTTPException
from fastapi.responses import JSONResponse
from app.core.utils import sanitize_text
from app.chatbot.logic import score_symptoms_from_text, analyze_message_with_rules
from app.chatbot.inference_stub import predict_from_features
from app.chatbot.ai_connector import load_model, predict as model_predict
from app.database.models import create_session, save_answer, fetch_answers, delete_session, create_alert
from starlette.concurrency import run_in_threadpool
from app.core.config import RULES_PATH, API_KEY
from app.core.config import SECRET_KEY
import uuid, json, datetime

router = APIRouter()


def require_api_key(request: Request):
    # simple API-key check if configured
    api_key = API_KEY
    if api_key:
        header_key = request.headers.get("x-api-key")
        if header_key != api_key:
            raise HTTPException(status_code=401, detail="Invalid API key")
    # if API_KEY not provided, optionally accept Bearer JWT
    if not api_key:
        auth = request.headers.get("authorization") or request.headers.get("Authorization")
        if auth and auth.lower().startswith("bearer "):
            token = auth.split(None, 1)[1]
            from app.auth.jwt_utils import decode_token

            payload = decode_token(token)
            if not payload:
                raise HTTPException(status_code=401, detail="Invalid token")
    return True
    return True


@router.post("/start")
async def start(request: Request, ok: bool = Depends(require_api_key)):
    payload = await request.json()
    user_id = payload.get("user_id")
    session_id = str(uuid.uuid4())
    # run DB write in threadpool to avoid blocking event loop
    await run_in_threadpool(create_session, session_id, user_id)
    return JSONResponse({"session_id": session_id, "next": "welcome"})


@router.post("/chat")
async def chat(request: Request, ok: bool = Depends(require_api_key)):
    payload = await request.json()
    message = sanitize_text(payload.get("message", ""))
    session_id = payload.get("session_id")
    if not message:
        raise HTTPException(status_code=400, detail="message is required")
    scoring = score_symptoms_from_text(message)
    return JSONResponse({"scoring": scoring, "suggestion": "If you'd like to save details, POST to /chatbot/answer"})


@router.post("/answer")
async def answer(request: Request, ok: bool = Depends(require_api_key)):
    payload = await request.json()
    session_id = payload.get("session_id")
    question_id = payload.get("question_id")
    answer = payload.get("answer")
    raw_text = sanitize_text(payload.get("raw_text", ""))
    if not session_id or not question_id or answer is None:
        raise HTTPException(status_code=400, detail="session_id, question_id and answer are required")
    # persist answer and fetch full history using threadpool
    await run_in_threadpool(save_answer, session_id, question_id, answer, raw_text)
    answers = await run_in_threadpool(fetch_answers, session_id)
    formatted = [{"question_id": a["question_id"], "answer": a["answer_json"]} for a in answers]
    action = analyze_message_with_rules(formatted)
    if action:
        try:
            if isinstance(action, str) and "emerg" in action.lower():
                await run_in_threadpool(create_alert, None, session_id, action, f"Rule triggered: {action}")
        except Exception:
            pass
        return JSONResponse({"action": action.lower(), "message": f"{action} condition detected"})
    return JSONResponse({"action": "continue", "next": "main_symptom"})


@router.post("/predict")
async def predict_route(request: Request, ok: bool = Depends(require_api_key)):
    payload = await request.json()
    features = payload.get("features")
    session_id = payload.get("session_id")
    if not features and session_id:
        answers = await run_in_threadpool(fetch_answers, session_id)
        from app.chatbot.logic import score_symptoms_from_text
        text = " ".join([json.dumps(a.get("answer_json", "")) for a in answers])
        sc = score_symptoms_from_text(text)
        features = list(sc.get("scores", {}).values()) or [0, 0, 0]
    if not features:
        raise HTTPException(status_code=400, detail="features or session_id required")
    try:
        if load_model():
            proba = model_predict(features)
            label = "High" if proba >= 0.7 else ("Medium" if proba >= 0.4 else "Low")
            return JSONResponse({"risk_score": proba, "risk_label": label})
        else:
            res = predict_from_features(features)
            return JSONResponse(res)
    except Exception:
        res = predict_from_features(features)
        return JSONResponse(res)


@router.get("/history/{session_id}")
async def history(session_id: str, ok: bool = Depends(require_api_key)):
    answers = await run_in_threadpool(fetch_answers, session_id)
    return JSONResponse({"answers": answers})


@router.post("/reset/{session_id}")
async def reset(session_id: str, ok: bool = Depends(require_api_key)):
    await run_in_threadpool(delete_session, session_id)
    return JSONResponse({"status": "reset"})

