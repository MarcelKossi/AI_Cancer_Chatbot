# app/routes/chatbot_routes.py
import uuid
import logging
from typing import Dict, Any, List, Optional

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
from app.chatbot.ai_connector import load_model, predict as model_predict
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

# Initialize Firebase Admin once (emulator or production)
try:
    initialize_firebase()
    logger.info("Firebase initialized for chatbot_routes")
except Exception as e:
    logger.warning("Firebase initialization in chatbot_routes failed (may be emulator). %s", e)


# ---------------------------
# AUTH - verifies Firebase ID token and attaches user info to request.state.user
# ---------------------------
def require_firebase_auth(request: Request):
    auth_header = request.headers.get("authorization") or request.headers.get("Authorization")
    if not auth_header or not auth_header.lower().startswith("bearer "):
        raise HTTPException(status_code=401, detail="Missing or invalid Authorization header. Use: Authorization: Bearer <firebase-id-token>")

    token = auth_header.split(None, 1)[1] if " " in auth_header else ""
    if not token:
        raise HTTPException(status_code=401, detail="Empty token")

    try:
        from firebase_admin import auth as firebase_auth
        decoded = firebase_auth.verify_id_token(token)
        request.state.user = {
            "uid": decoded.get("uid"),
            "email": decoded.get("email"),
            "claims": decoded,
        }
        return True
    except Exception as e:
        logger.exception("Firebase token verification failed: %s", e)
        raise HTTPException(status_code=401, detail=f"Invalid Firebase token: {e}")


# ---------------------------
# Suggestions endpoint
# ---------------------------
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
        for sid, s in (data.get("symptoms") or {}).items():
            name = s.get("name", "")
            syns = s.get("synonyms", []) or []
            if q in name.lower() and name not in seen:
                suggestions.append({"id": sid, "text": name})
                seen.add(name)
            for syn in syns:
                if q in syn.lower() and syn not in seen:
                    suggestions.append({"id": sid, "text": syn})
                    seen.add(syn)
        return JSONResponse({"suggestions": suggestions[:10]})
    except Exception as e:
        logger.exception("Failed to compute suggestions: %s", e)
        return JSONResponse({"suggestions": [], "error": "Failed to get suggestions"})


# ---------------------------
# Start session
# ---------------------------
@router.post("/start")
async def start(request: Request, ok: bool = Depends(require_firebase_auth)):
    check_rate_limit(request, "10/minute")
    try:
        payload = await request.json()
        user_id = payload.get("user_id") or request.state.user.get("uid")
        session_id = str(uuid.uuid4())
        await run_in_threadpool(create_session, session_id, user_id)
        logger.info("Session started: %s for user %s", session_id, user_id)
        return JSONResponse({"session_id": session_id, "next": "welcome"})
    except Exception as e:
        logger.exception("Failed to start session: %s", e)
        raise HTTPException(status_code=500, detail=str(e))


# ---------------------------
# Primary message endpoint
# ---------------------------
@router.post("/message")
async def message_endpoint(request: Request, ok: bool = Depends(require_firebase_auth)):
    """
    Accept user message and:
      - collect symptoms across messages
      - on finish compute risk via YAML or ML fallback
      - write Firestore prediction
      - return medical-safe response
    """
    check_rate_limit(request, "20/minute")

    payload = await request.json()
    text = sanitize_text(payload.get("message") or payload.get("text") or "")
    if not text:
        raise HTTPException(status_code=400, detail="message/text is required")

    user = request.state.user
    user_id = user.get("uid")
    if not user_id:
        raise HTTPException(status_code=401, detail="Unable to extract user ID from token")

    chat_id = payload.get("session_id") or str(uuid.uuid4())

    # Firestore init
    try:
        initialize_firebase()
        db = get_firestore_db()
    except Exception as e:
        logger.exception("Firestore init failed: %s", e)
        raise HTTPException(status_code=500, detail="Firestore unavailable")

    user_doc = db.collection("users").document(user_id)
    chat_doc_ref = user_doc.collection("chats").document(chat_id)

    if not chat_doc_ref.get().exists:
        chat_doc_ref.set({
            "title": f"Chat {chat_id[:8]}",
            "createdAt": firestore.SERVER_TIMESTAMP
        })

    session_state_ref = chat_doc_ref.collection("session").document("state")

    # ---------------- HELPERS ----------------

    def _get_state():
        d = session_state_ref.get()
        return d.to_dict() if d.exists else {"symptoms": []}

    def _append_symptoms(new_ids):
        st = _get_state()
        cur = set(st.get("symptoms", []))
        for s in new_ids:
            cur.add(s)
        session_state_ref.set({"symptoms": list(cur)}, merge=True)
        return list(cur)

    def _clear_state():
        try:
            session_state_ref.delete()
        except:
            pass

    def _save_bot_message(content: str):
        ref = chat_doc_ref.collection("messages").document()
        ref.set({
            "content": content,
            "isUser": False,
            "timestamp": firestore.SERVER_TIMESTAMP
        })
        return ref.id

    # ---------------- SYMPTOM ANALYSIS ----------------

    scoring = score_symptoms_from_text(text)
    matched_ids = scoring.get("matched", []) or []

    greetings = {"hi", "hello", "hey", "good morning", "good afternoon", "good evening"}
    lower_text = text.lower().strip()

    if any(lower_text.startswith(g) for g in greetings):
        reply = "Hello! How can I assist you today?"
        bot_id = await run_in_threadpool(_save_bot_message, reply)
        return {"status": "greeting", "message": reply, "session_id": chat_id, "ai_message_id": bot_id}

    all_symptoms = await run_in_threadpool(_append_symptoms, matched_ids)

    finishing_words = {"no", "none", "nothing", "no more", "done", "finished", "that's all"}
    user_finished = lower_text in finishing_words

    if not user_finished:
        reply = "Alright, I’ve noted that. Do you have any other symptoms?"
        bot_id = await run_in_threadpool(_save_bot_message, reply)
        return {"status": "collecting", "session_id": chat_id, "symptoms": all_symptoms, "message": reply, "ai_message_id": bot_id}

    # ---------------- FINAL DIAGNOSIS STAGE ----------------

    if not all_symptoms:
        all_symptoms = matched_ids

    data = load_symptoms_data()
    readable_names = [
        data.get("symptoms", {}).get(sid, {}).get("name", sid)
        for sid in all_symptoms
    ]

    risk_map = compute_risk_scores_from_symptoms(all_symptoms)

    best_score = 0.0
    best_label = "Unknown"
    cancer_type = "Unknown"
    matched_for_best = []
    used_engine = "yaml"

    for cid, info in risk_map.items():
        sc = float(info.get("score", 0.0))
        if sc > best_score:
            best_score = sc
            best_label = info.get("label", "Unknown")
            cancer_type = cid
            matched_for_best = info.get("matched", [])

    # fallback to ML
    if best_score <= 0:
        try:
            features = list(scoring.get("scores", {}).values())
            if load_model():
                model_pred = model_predict(features)
            else:
                model_pred = predict_from_features(features)

            m_score = float(model_pred.get("risk_score", 0.0))
            m_label = model_pred.get("risk_label", "Unknown")
            m_cancer = model_pred.get("cancer_type")

            if m_score > best_score:
                best_score = m_score
                best_label = m_label
                cancer_type = m_cancer or cancer_type
                matched_for_best = all_symptoms
                used_engine = "model"
        except:
            pass

    # ---------------- FORMAT DISPLAY ----------------

    cancer_type = cancer_type.replace("_", " ").title() if isinstance(cancer_type, str) else "Unknown"
    risk_percent = round(best_score * 100, 1) if 0 <= best_score <= 1 else round(best_score, 1)
    symptoms_str = ", ".join(readable_names)

    STRONG_THRESHOLD = 0.45
    WEAK_THRESHOLD = 0.20

    if best_score <= WEAK_THRESHOLD:
        final_message = (
            f"You reported: {symptoms_str}.\n\n"
            "These symptoms do **not clearly point to cancer** based on current information.\n\n"
            "They may also be related to infections, inflammation, or non-cancer conditions.\n\n"
            "If symptoms persist, worsen, or cause concern, please consult a healthcare professional."
        )

    elif best_score < STRONG_THRESHOLD:
        final_message = (
            f"Based on the symptoms you provided ({symptoms_str}), "
            "there is **insufficient evidence for a reliable cancer conclusion**.\n\n"
            f"This pattern shows a low association with {cancer_type}.\n\n"
            "For accurate diagnosis, medical testing is required.\n\n"
            "Please seek medical advice."
        )

    else:
        final_message = (
            f"Based on the symptoms you provided ({symptoms_str}), "
            f"there is a possible association with **{cancer_type}**.\n\n"
            f"Estimated risk level: **{best_label} ({risk_percent}%)**.\n\n"
            "This is NOT a diagnosis. Only medical evaluation and laboratory tests can confirm disease.\n\n"
            "Please consult a healthcare professional as soon as possible."
        )

    # ---------------- SAVE RESULTS ----------------

    bot_msg_id = await run_in_threadpool(_save_bot_message, final_message)

    def _save_prediction():
        ref = db.collection("predictions").document()
        ref.set({
            "userId": user_id,
            "sessionId": chat_id,
            "symptoms": all_symptoms,
            "symptom_names": readable_names,
            "prediction": {
                "risk_score": best_score,
                "risk_percent": risk_percent,
                "risk_label": best_label,
                "cancer_type": cancer_type,
                "engine": used_engine,
                "matched": matched_for_best,
            },
            "scores": scoring.get("scores", {}),
            "createdAt": firestore.SERVER_TIMESTAMP
        })
        return ref.id

    pred_id = await run_in_threadpool(_save_prediction)
    await run_in_threadpool(_clear_state)

    return {
        "status": "done",
        "session_id": chat_id,
        "message": final_message,
        "ai_message_id": bot_msg_id,
        "prediction_id": pred_id,
        "prediction": {
            "risk_score": best_score,
            "risk_percent": risk_percent,
            "risk_label": best_label,
            "cancer_type": cancer_type,
            "engine": used_engine
        }
    }
# ---------------------------
# History, reset, helpers
# ---------------------------
@router.get("/history/{session_id}")
async def history(session_id: str, request: Request, ok: bool = Depends(require_firebase_auth)):
    user = request.state.user
    user_id = user.get("uid")
    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(status_code=403, detail="Not your session")
    answers = await run_in_threadpool(fetch_answers, session_id)
    return JSONResponse({"answers": answers})


@router.post("/reset/{session_id}")
async def reset(session_id: str, request: Request, ok: bool = Depends(require_firebase_auth)):
    user = request.state.user
    user_id = user.get("uid")
    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(status_code=403, detail="Not your session")
    await run_in_threadpool(delete_session, session_id)
    return JSONResponse({"status": "reset"})


# ---------------------------
# Lightweight chat analysis endpoint
# ---------------------------
@router.post("/chat")
async def chat(request: Request, ok: bool = Depends(require_firebase_auth)):
    payload = await request.json()
    message = sanitize_text(payload.get("message", ""))
    if not message:
        raise HTTPException(status_code=400, detail="message is required")
    scoring = score_symptoms_from_text(message)
    return JSONResponse({"scoring": scoring, "suggestion": "If you'd like to save details, POST to /chatbot/answer"})
