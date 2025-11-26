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
      - accumulate symptom ids in users/{uid}/chats/{chatId}/session/state
      - respond "noted..." until user signals finished (no/done/etc)
      - on finished compute risk via YAML engine (preferred) or fallback to model/stub
      - save bot reply to users/{uid}/chats/{chatId}/messages and a predictions doc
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

    # Firestore client (emulator or production)
    try:
        initialize_firebase()
        db = get_firestore_db()
    except Exception as e:
        logger.exception("Failed to initialize Firestore: %s", e)
        raise HTTPException(status_code=500, detail="Failed to initialize Firestore")

    # Ensure chat doc exists under users/{uid}/chats/{chatId}
    user_doc = db.collection("users").document(user_id)
    chat_doc_ref = user_doc.collection("chats").document(chat_id)
    try:
        # create minimal chat doc if missing
        if not chat_doc_ref.get().exists:
            chat_doc_ref.set({
                "title": f"Chat {chat_id[:8]}",
                "createdAt": firestore.SERVER_TIMESTAMP,
            })
    except Exception:
        # ignore minor race conditions
        pass

    # Session state doc used to accumulate symptoms across messages
    session_state_ref = chat_doc_ref.collection("session").document("state")

    # helpers (run synchronously inside run_in_threadpool where used)
    def _get_state() -> Dict[str, Any]:
        d = session_state_ref.get()
        if not d.exists:
            return {"symptoms": []}
        return d.to_dict() or {"symptoms": []}

    def _append_symptoms(new_ids: List[str]) -> List[str]:
        st = _get_state()
        cur = set(st.get("symptoms", []) or [])
        for s in new_ids:
            cur.add(s)
        session_state_ref.set({"symptoms": list(cur)}, merge=True)
        return list(cur)

    def _clear_state():
        try:
            session_state_ref.delete()
        except Exception:
            # ignore if already deleted
            pass

    def _save_bot_message(content: str) -> str:
        msg_ref = chat_doc_ref.collection("messages").document()
        msg_ref.set({
            "content": content,
            "isUser": False,
            "timestamp": firestore.SERVER_TIMESTAMP,
        })
        return msg_ref.id

    # Analyze this message for symptoms
    try:
        scoring = score_symptoms_from_text(text)
        matched_ids = scoring.get("matched", []) or []
    except Exception as e:
        logger.exception("Scoring failed: %s", e)
        scoring = {"matched": [], "scores": {}}
        matched_ids = []

    # Detect greeting shortcuts
    greetings = {"hi", "hello", "hey", "good morning", "good afternoon", "good evening"}
    lower_text = text.lower().strip()
    if any(lower_text.startswith(g) for g in greetings):
        bot_reply = "Hello! How can I assist you today?"
        bot_id = await run_in_threadpool(_save_bot_message, bot_reply)
        return JSONResponse({"status": "greeting", "session_id": chat_id, "message": bot_reply, "ai_message_id": bot_id})

    # Append detected to session symptoms
    all_symptoms = await run_in_threadpool(_append_symptoms, matched_ids)

    # Check finishing words
    finishing_words = {"no", "none", "nothing", "no more", "done", "finished", "that's all"}
    user_finished = lower_text in finishing_words

    if not user_finished:
        bot_reply = "Alright, I’ve noted that. Do you have any other symptoms?"
        bot_id = await run_in_threadpool(_save_bot_message, bot_reply)
        return JSONResponse({
            "status": "collecting",
            "session_id": chat_id,
            "symptoms": all_symptoms,
            "message": bot_reply,
            "ai_message_id": bot_id,
        })

    # --------- User finished collection -> FINAL PREDICTION ----------
    # If there were none accumulated but this message had matches, use them
    if not all_symptoms:
        all_symptoms = matched_ids

    # Load human-readable symptom names for reply
    try:
        symptoms_data = load_symptoms_data()
    except Exception:
        symptoms_data = {"symptoms": {}}

    readable_names = [symptoms_data.get("symptoms", {}).get(sid, {}).get("name", sid) for sid in all_symptoms]

    # First preference: compute via YAML engine
    try:
        risk_map = compute_risk_scores_from_symptoms(all_symptoms or [])
        # choose best by highest score
        if risk_map:
            best_id = max(risk_map.keys(), key=lambda k: float(risk_map[k].get("score", 0.0)))
            best = risk_map.get(best_id, {})
            risk_score = float(best.get("score", 0.0))
            risk_label = best.get("label", "Unknown")
            cancer_type = best_id
            matched_for_best = best.get("matched", [])
            used_engine = "yaml"
        else:
            # no risk_map entries
            risk_score = 0.0
            risk_label = "Unknown"
            cancer_type = "unknown"
            matched_for_best = []
            used_engine = "none"
    except Exception as e:
        logger.exception("YAML risk computation failed: %s", e)
        risk_score = 0.0
        risk_label = "Unknown"
        cancer_type = "unknown"
        matched_for_best = []
        used_engine = "error"

    # If YAML returned nothing useful (all zero) we can optionally try model/stub
    try_model_fallback = (not any(risk_map.values())) if isinstance(risk_map, dict) else True
    if used_engine in ("none", "error") or (isinstance(risk_score, float) and risk_score <= 0.0):
        # try ML model fallback if available
        try:
            # Build feature vector from symptom scores (consistent ordering not critical for stub)
            features = list(score_symptoms_from_text(" ".join(all_symptoms)).get("scores", {}).values())
            if load_model():
                model_pred = model_predict(features)
            else:
                model_pred = predict_from_features(features)
            # unify fields
            m_score = float(model_pred.get("risk_score", 0.0))
            m_label = model_pred.get("risk_label", model_pred.get("label", "Unknown"))
            if m_score > risk_score:
                risk_score = m_score
                risk_label = m_label
                cancer_type = model_pred.get("cancer_type", cancer_type)
                matched_for_best = all_symptoms
                used_engine = "model"
        except Exception:
            # swallow model errors; keep YAML result
            pass

    # Format percent
    try:
        if 0.0 <= risk_score <= 1.0:
            risk_percent = round(risk_score * 100.0, 1)
        else:
            risk_percent = round(float(risk_score), 1)
    except Exception:
        risk_percent = 0.0

    # Build user-facing reply text
    # Example: Symptoms detected: X, Y. Estimated risk: Prostate Cancer → Risk level: High (83.3%).
    pretty_cancer = (cancer_type.replace("_", " ").title()) if isinstance(cancer_type, str) else str(cancer_type)
    ai_response_parts = []
    if readable_names:
        ai_response_parts.append(f"Symptoms detected: {', '.join(readable_names)}.")
    ai_response_parts.append(f"Estimated cancer type: {pretty_cancer} → Risk level: {risk_label} ({risk_percent}%).")
    ai_response_parts.append("Please consult a qualified healthcare professional for proper medical evaluation.")
    ai_response_text = " ".join(ai_response_parts)

    # Save bot message
    try:
        bot_msg_id = await run_in_threadpool(_save_bot_message, ai_response_text)
    except Exception:
        bot_msg_id = None

    # Persist prediction doc
    def _write_prediction_doc():
        ref = db.collection("predictions").document()
        ref.set({
            "userId": user_id,
            "sessionId": chat_id,
            "symptoms": all_symptoms,
            "symptom_names": readable_names,
            "prediction": {
                "risk_score": risk_score,
                "risk_percent": risk_percent,
                "risk_label": risk_label,
                "cancer_type": cancer_type,
                "engine": used_engine,
                "matched": matched_for_best,
            },
            "scores": scoring.get("scores", {}) if isinstance(scoring, dict) else {},
            "createdAt": firestore.SERVER_TIMESTAMP,
        })
        return ref.id

    try:
        pred_id = await run_in_threadpool(_write_prediction_doc)
    except Exception as e:
        logger.exception("Failed to save prediction doc: %s", e)
        pred_id = None

    # Run rules engine to detect urgent red flags and optionally create alert
    try:
        action = analyze_message_with_rules([{"question_id": "free_text", "answer": text}])
        if action and isinstance(action, str) and "emerg" in action.lower():
            try:
                await run_in_threadpool(create_alert, user_id, chat_id, action, f"Rule triggered: {action}")
                logger.warning("Emergency alert created for user %s: %s", user_id, action)
            except Exception as e:
                logger.exception("Failed to create alert: %s", e)
    except Exception as e:
        logger.exception("Rule analysis failed: %s", e)

    # Clear session accumulation
    try:
        await run_in_threadpool(_clear_state)
    except Exception:
        pass

    return JSONResponse({
        "status": "done",
        "session_id": chat_id,
        "message": ai_response_text,
        "ai_message_id": bot_msg_id,
        "prediction_id": pred_id,
        "prediction": {
            "risk_score": risk_score,
            "risk_percent": risk_percent,
            "risk_label": risk_label,
            "cancer_type": cancer_type,
            "engine": used_engine,
        },
    })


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
