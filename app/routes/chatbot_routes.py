# app/routes/chatbot_routes.py
import uuid
import logging
from typing import Dict, Any

from fastapi import APIRouter, Request, Depends, HTTPException, Query
from fastapi.responses import JSONResponse
from starlette.concurrency import run_in_threadpool

from firebase_admin import firestore
from app.core.firebase_config import initialize_firebase, get_firestore_db
from app.core.rate_limit import check_rate_limit
from app.core.utils import sanitize_text

from app.chatbot.logic import (
    score_symptoms_from_text,
    load_symptoms_data,
    compute_risk_scores_from_symptoms,
    analyze_message_with_rules,
)
from app.chatbot.ai_connector import (
    load_model,
    predict as model_predict,
)
from app.chatbot.inference_stub import predict_from_features

from app.database.models import (
    create_session,
    fetch_answers,
    delete_session,
    create_alert,
    get_session_owner,
)

logger = logging.getLogger(__name__)
router = APIRouter()


# -----------------------------------------------------------
# Firebase Auth Validation
# -----------------------------------------------------------
def require_firebase_auth(request: Request):
    auth_header = request.headers.get("authorization") or request.headers.get("Authorization")

    if not auth_header or not auth_header.lower().startswith("bearer "):
        raise HTTPException(401, "Missing Authorization: Bearer <token>")

    token = auth_header.split(" ", 1)[1]

    from firebase_admin import auth as firebase_auth
    try:
        decoded = firebase_auth.verify_id_token(token)
        request.state.user = {
            "uid": decoded.get("uid"),
            "email": decoded.get("email"),
        }
        return True
    except Exception as e:
        logger.exception("Firebase token invalid")
        raise HTTPException(401, f"Invalid Firebase token: {e}")


# -----------------------------------------------------------
# Suggestions
# -----------------------------------------------------------
@router.get("/suggestions")
async def get_suggestions(
        request: Request,
        query: str = Query(..., min_length=2),
        ok: bool = Depends(require_firebase_auth),
):
    check_rate_limit(request, "30/minute")
    try:
        data = load_symptoms_data()
        q = query.lower().strip()
        suggestions = []
        seen = set()

        for sid, s in data.get("symptoms", {}).items():
            name = s.get("name", "")
            syns = s.get("synonyms", [])

            if q in name.lower() and name not in seen:
                suggestions.append({"id": sid, "text": name})
                seen.add(name)

            for sn in syns:
                if q in sn.lower() and sn not in seen:
                    suggestions.append({"id": sid, "text": sn})
                    seen.add(sn)

        return {"suggestions": suggestions[:10]}

    except Exception:
        return {"suggestions": []}


# -----------------------------------------------------------
# Start Session
# -----------------------------------------------------------
@router.post("/start")
async def start(request: Request, ok: bool = Depends(require_firebase_auth)):
    check_rate_limit(request, "10/minute")

    payload = await request.json()
    user_id = payload.get("user_id") or request.state.user["uid"]

    session_id = str(uuid.uuid4())

    await run_in_threadpool(create_session, session_id, user_id)

    return {"session_id": session_id, "next": "welcome"}


# -----------------------------------------------------------
# MAIN MESSAGE ENDPOINT — NEW CLEAN VERSION
# -----------------------------------------------------------
@router.post("/message")
async def message_endpoint(request: Request, ok: bool = Depends(require_firebase_auth)):
    """
    NEW FLOW:
    --------------------------
    ✓ Do NOT save user message (frontend already does)
    ✓ Accumulate symptoms in sessionState doc
    ✓ Respond "noted..." until user types done/no/finished
    ✓ On finished → run model once
    ✓ Save only AI message in Firestore
    ✓ Risk shown as percentage
    ✓ Clear sessionState
    """
    check_rate_limit(request, "20/minute")

    payload = await request.json()
    text = sanitize_text(payload.get("message") or payload.get("text"))
    if not text:
        raise HTTPException(400, "message/text required")

    user = request.state.user
    user_id = user["uid"]

    chat_id = payload.get("session_id") or str(uuid.uuid4())

    initialize_firebase()
    db = get_firestore_db()

    # Ensure chat exists
    user_doc = db.collection("users").document(user_id)
    chat_doc = user_doc.collection("chats").document(chat_id)

    if not chat_doc.get().exists:
        chat_doc.set({
            "title": f"Chat {chat_id[:8]}",
            "createdAt": firestore.SERVER_TIMESTAMP
        })

    # Session state document
    session_state_ref = chat_doc.collection("session").document("state")

    # Helpers ---------------------------------------------------
    def _get_state():
        d = session_state_ref.get()
        if d.exists:
            return d.to_dict()
        return {"symptoms": []}

    def _append_symptoms(new_ids):
        st = _get_state()
        cur = set(st.get("symptoms", []))
        for s in new_ids:
            cur.add(s)
        session_state_ref.set({"symptoms": list(cur)}, merge=True)
        return list(cur)

    def _clear_state():
        session_state_ref.delete()

    def _save_bot(content: str):
        msg_ref = chat_doc.collection("messages").document()
        msg_ref.set({
            "content": content,
            "isUser": False,
            "timestamp": firestore.SERVER_TIMESTAMP,
        })
        return msg_ref.id
    # -----------------------------------------------------------

    # Detect symptoms in this message
    scoring = score_symptoms_from_text(text)
    matched_ids = scoring.get("matched", [])

    # greeting?
    greetings = {"hi", "hello", "hey", "good morning", "good afternoon", "good evening"}
    lower = text.lower()

    if any(lower.startswith(g) for g in greetings):
        reply = "Hello! How can I assist you today?"
        bot_id = await run_in_threadpool(_save_bot, reply)
        return {"status": "greeting", "message": reply, "ai_message_id": bot_id}

    # Update accumulated symptoms
    all_symptoms = await run_in_threadpool(_append_symptoms, matched_ids)

    # check finishing
    done_words = {"no", "done", "none", "no more", "finished", "nothing"}
    user_finished = lower in done_words

    if not user_finished:
        reply = "Alright, I’ve noted that. Do you have any other symptoms?"
        bot_id = await run_in_threadpool(_save_bot, reply)

        return {
            "status": "collecting",
            "message": reply,
            "symptoms": all_symptoms,
            "ai_message_id": bot_id,
        }

    #
    # FINAL PREDICTION
    #
    # If accidental finish with no symptoms
    if not all_symptoms:
        all_symptoms = matched_ids

    # Convert symptoms to features
    try:
        features = list(
            score_symptoms_from_text(" ".join(all_symptoms)).get("scores", {}).values()
        )
    except:
        features = list(scoring.get("scores", {}).values())

    # Predict
    try:
        if load_model():
            pred = model_predict(features)
        else:
            pred = predict_from_features(features)
    except:
        pred = {"risk_score": 0.0, "risk_label": "Unknown"}

    risk_score = float(pred.get("risk_score", 0))
    risk_label = pred.get("risk_label", "Unknown")

    # convert to percent (0–100)
    if 0 <= risk_score <= 1:
        risk_percent = f"{round(risk_score * 100, 1)}%"
    else:
        risk_percent = str(round(risk_score, 1))

    # Build symptom names
    data = load_symptoms_data()
    names = []
    for sid in all_symptoms:
        names.append(data["symptoms"].get(sid, {}).get("name", sid))

    reply = (
        f"Symptoms detected: {', '.join(names)}. "
        f"Estimated risk: {risk_label} (score: {risk_percent}). "
        f"Please consult a qualified healthcare professional for proper evaluation."
    )

    bot_id = await run_in_threadpool(_save_bot, reply)

    # Save prediction
    def _save_prediction():
        ref = db.collection("predictions").document()
        ref.set({
            "userId": user_id,
            "sessionId": chat_id,
            "symptoms": all_symptoms,
            "prediction": pred,
            "createdAt": firestore.SERVER_TIMESTAMP,
        })
        return ref.id

    pred_id = await run_in_threadpool(_save_prediction)

    # clear session
    await run_in_threadpool(_clear_state)

    return {
        "status": "done",
        "message": reply,
        "ai_message_id": bot_id,
        "prediction_id": pred_id,
    }


# -----------------------------------------------------------
# History + reset
# -----------------------------------------------------------
@router.get("/history/{session_id}")
async def history(session_id: str, request: Request, ok: bool = Depends(require_firebase_auth)):
    user_id = request.state.user["uid"]

    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(403, "Not your session")

    answers = await run_in_threadpool(fetch_answers, session_id)

    return {"answers": answers}


@router.post("/reset/{session_id}")
async def reset(session_id: str, request: Request, ok: bool = Depends(require_firebase_auth)):
    user_id = request.state.user["uid"]

    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(403, "Not your session")

    await run_in_threadpool(delete_session, session_id)
    return {"status": "reset"}


# -----------------------------------------------------------
# Lightweight (optional)
# -----------------------------------------------------------
@router.post("/chat")
async def chat(request: Request, ok: bool = Depends(require_firebase_auth)):
    payload = await request.json()
    msg = sanitize_text(payload.get("message", ""))
    sc = score_symptoms_from_text(msg)
    return {"scoring": sc}
