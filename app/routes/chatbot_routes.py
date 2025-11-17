from fastapi import APIRouter, Request, Depends, HTTPException
from fastapi.responses import JSONResponse
from app.core.utils import sanitize_text
from app.chatbot.logic import score_symptoms_from_text, analyze_message_with_rules
from app.chatbot.inference_stub import predict_from_features
from app.chatbot.ai_connector import load_model, predict as model_predict
from app.database.models import create_session, save_answer, fetch_answers, delete_session, create_alert, get_session_owner
from starlette.concurrency import run_in_threadpool
from app.core.config import RULES_PATH, API_KEY
from app.core.config import SECRET_KEY
import uuid, json, datetime
from app.core.firebase_config import initialize_firebase, get_firestore_db
from firebase_admin import firestore

router = APIRouter()


def require_firebase_auth(request: Request):
    """
    Verify Firebase ID token in Authorization header.
    This is the ONLY authentication method supported.
    
    Backend requires:
    - FIREBASE_CREDENTIALS_PATH env var (production) OR
    - FIREBASE_EMULATOR_ENABLED + FIREBASE_EMULATOR_HOST (local dev)
    """
    auth_header = request.headers.get("authorization") or request.headers.get("Authorization")
    if not auth_header or not auth_header.lower().startswith("bearer "):
        raise HTTPException(status_code=401, detail="Missing or invalid Authorization header. Use: Authorization: Bearer <firebase-id-token>")

    token = auth_header.split(None, 1)[1] if " " in auth_header else ""
    if not token:
        raise HTTPException(status_code=401, detail="Empty token")

    try:
        from firebase_admin import auth as firebase_auth
        decoded = firebase_auth.verify_id_token(token)
        # Attach Firebase user info to request state
        request.state.user = {
            "uid": decoded.get("uid"),
            "email": decoded.get("email"),
            "claims": decoded
        }
        return True
    except Exception as e:
        raise HTTPException(status_code=401, detail=f"Invalid Firebase token: {str(e)}")


@router.post("/start")
async def start(request: Request, ok: bool = Depends(require_firebase_auth)):
    payload = await request.json()
    user_id = payload.get("user_id")
    session_id = str(uuid.uuid4())
    # run DB write in threadpool to avoid blocking event loop
    await run_in_threadpool(create_session, session_id, user_id)
    return JSONResponse({"session_id": session_id, "next": "welcome"})


@router.post("/chat")
async def chat(request: Request, ok: bool = Depends(require_firebase_auth)):
    payload = await request.json()
    message = sanitize_text(payload.get("message", ""))
    session_id = payload.get("session_id")
    if not message:
        raise HTTPException(status_code=400, detail="message is required")
    scoring = score_symptoms_from_text(message)
    return JSONResponse({"scoring": scoring, "suggestion": "If you'd like to save details, POST to /chatbot/answer"})


@router.post("/answer")
async def answer(request: Request, ok: bool = Depends(require_firebase_auth)):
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
async def predict_route(request: Request, ok: bool = Depends(require_firebase_auth)):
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
async def history(session_id: str, request: Request, ok: bool = Depends(require_firebase_auth)):
    """Retrieve chat history for a session. User must own the session.
    
    Security: Validates that the requesting user (Firebase UID) owns the session.
    """
    user_id = request.state.user.get("uid")
    
    # Verify session ownership
    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(status_code=403, detail="Access denied: Session not found or not owned by you")
    
    answers = await run_in_threadpool(fetch_answers, session_id)
    return JSONResponse({"answers": answers})


@router.post("/reset/{session_id}")
async def reset(session_id: str, request: Request, ok: bool = Depends(require_firebase_auth)):
    """Reset a session (delete all answers and session record). User must own the session.
    
    Security: Validates that the requesting user (Firebase UID) owns the session.
    """
    user_id = request.state.user.get("uid")
    
    # Verify session ownership
    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(status_code=403, detail="Access denied: Session not found or not owned by you")
    
    await run_in_threadpool(delete_session, session_id)
    return JSONResponse({"status": "reset"})



@router.post("/message")
async def message_endpoint(request: Request, ok: bool = Depends(require_firebase_auth)):
    """Accept a user chat message, run scoring/prediction and persist to Firestore.

    Authentication: Firebase ID token REQUIRED (verified in require_firebase_auth).
    User ID is extracted from Firebase token claims.
    """
    payload = await request.json()
    text = sanitize_text(payload.get("message") or payload.get("text") or "")
    if not text:
        raise HTTPException(status_code=400, detail="message/text is required")

    # Extract user_id from Firebase token (set by require_firebase_auth)
    user = request.state.user
    user_id = user.get("uid")
    if not user_id:
        raise HTTPException(status_code=401, detail="Unable to extract user ID from Firebase token")

    session_id = payload.get("session_id") or str(uuid.uuid4())

    # Initialize Firebase and persist to Firestore (REQUIRED, not optional)
    try:
        initialize_firebase()
        db = get_firestore_db()
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to initialize Firestore: {e}")

    # Prepare message doc
    msg_type = payload.get("type", "text")
    message_doc = {
        "userId": user_id,
        "sessionId": session_id,
        "content": text,
        "type": msg_type,
        "raw": payload.get("raw", {}),
        "createdAt": firestore.SERVER_TIMESTAMP,
    }

    # Write chat message
    def _write_message(db_client, collection, doc):
        ref = db_client.collection(collection).document()
        ref.set(doc)
        return ref.id

    try:
        chat_id = await run_in_threadpool(_write_message, db, "chats", message_doc)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to save chat message: {e}")

    # Scoring and prediction
    scoring = score_symptoms_from_text(text)
    features = list(scoring.get("scores", {}).values()) or [0, 0, 0]

    try:
        if load_model():
            proba = model_predict(features)
            pred_result = {"risk_score": proba, "risk_label": ("High" if proba >= 0.7 else ("Medium" if proba >= 0.4 else "Low"))}
        else:
            pred_result = predict_from_features(features)
    except Exception:
        pred_result = predict_from_features(features)

    # Persist prediction record
    def _write_prediction(db_client, collection, doc):
        ref = db_client.collection(collection).document()
        ref.set(doc)
        return ref.id

    pred_doc = {
        "userId": user_id,
        "sessionId": session_id,
        "chatId": chat_id,
        "symptoms": scoring.get("matched") or [],
        "scores": scoring.get("scores") or {},
        "prediction": pred_result,
        "createdAt": firestore.SERVER_TIMESTAMP,
    }

    try:
        pred_id = await run_in_threadpool(_write_prediction, db, "predictions", pred_doc)
    except Exception:
        pred_id = None

    response = {
        "chat_id": chat_id,
        "session_id": session_id,
        "prediction_id": pred_id,
        "scoring": scoring,
        "prediction": pred_result,
        "next": "continue",
    }

    # Check simple rules and create alert if needed
    try:
        action = analyze_message_with_rules([{"question_id": "free_text", "answer": text}])
        if action and isinstance(action, str) and "emerg" in action.lower():
            try:
                await run_in_threadpool(create_alert, user_id, session_id, action, f"Rule from /message: {action}")
            except Exception:
                pass
            response["action"] = action.lower()
    except Exception:
        pass

    return JSONResponse(response)

