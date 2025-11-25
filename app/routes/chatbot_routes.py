# app/routes/chatbot_routes.py

from fastapi import APIRouter, Request, Depends, HTTPException, Query
from fastapi.responses import JSONResponse
from starlette.concurrency import run_in_threadpool

import uuid
import json
import logging

from firebase_admin import firestore

from app.core.rate_limit import check_rate_limit
from app.core.utils import sanitize_text
from app.chatbot.logic import score_symptoms_from_text, analyze_message_with_rules, load_symptoms_data
from app.chatbot.inference_stub import predict_from_features
from app.chatbot.ai_connector import load_model, predict as model_predict
from app.database.models import (
    create_session, save_answer, fetch_answers,
    delete_session, create_alert, get_session_owner,
)
from app.core.firebase_config import initialize_firebase, get_firestore_db


# ---------------------------
# INITIALIZATION
# ---------------------------

logger = logging.getLogger(__name__)
router = APIRouter()

try:
    initialize_firebase()
except Exception as e:
    logger.warning("Firebase startup init failed: %s", e)


# ---------------------------
# AUTH
# ---------------------------

def require_firebase_auth(request: Request):
    """Validate Firebase ID token."""
    auth_header = request.headers.get("authorization") or request.headers.get("Authorization")
    if not auth_header or not auth_header.lower().startswith("bearer "):
        raise HTTPException(status_code=401, detail="Missing or invalid Authorization header")

    token = auth_header.split(None, 1)[1]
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
        logger.error("Firebase authentication failed: %s", e, exc_info=True)
        raise HTTPException(status_code=401, detail="Invalid Firebase token")


# ---------------------------
# SUGGESTIONS ROUTE
# ---------------------------

@router.get("/suggestions")
async def get_suggestions(
        request: Request,
        query: str = Query(..., min_length=2),
        ok: bool = Depends(require_firebase_auth),
):
    check_rate_limit(request, "30/minute")

    data = load_symptoms_data()
    query_lower = query.lower().strip()
    suggestions = []
    seen = set()

    for sid, s in data.get("symptoms", {}).items():
        name = s.get("name", "")
        syns = s.get("synonyms", [])

        if query_lower in name.lower() and name not in seen:
            suggestions.append({"id": sid, "text": name, "type": "symptom"})
            seen.add(name)

        for syn in syns:
            if query_lower in syn.lower() and syn not in seen:
                suggestions.append({"id": sid, "text": syn, "type": "symptom"})
                seen.add(syn)

    return {"suggestions": suggestions[:10]}


# ---------------------------
# MAIN CHAT: SYMPTOM COLLECTION + FINAL PREDICTION
# ---------------------------

@router.post("/message")
async def message_endpoint(request: Request, ok: bool = Depends(require_firebase_auth)):
    check_rate_limit(request, "20/minute")

    payload = await request.json()
    text = sanitize_text(payload.get("message") or payload.get("text") or "")
    if not text:
        raise HTTPException(status_code=400, detail="message/text is required")

    user = request.state.user
    user_id = user.get("uid")
    session_id = payload.get("session_id") or str(uuid.uuid4())

    # Init Firestore
    initialize_firebase()
    db = get_firestore_db()

    # ---------------------------
    # Extract symptoms from new text
    # ---------------------------
    scoring = score_symptoms_from_text(text)
    new_symptoms = scoring.get("matched") or []

    # ---------------------------
    # Load previous symptoms
    # ---------------------------
    session_ref = (
        db.collection("users")
        .document(user_id)
        .collection("sessions")
        .document(session_id)
    )

    previous = session_ref.get().to_dict() or {}
    prev_symptoms = previous.get("symptoms", [])

    # Update
    updated_symptoms = list(set(prev_symptoms + new_symptoms))

    # Save
    session_ref.set({"symptoms": updated_symptoms}, merge=True)

    # ---------------------------
    # Detect if user is DONE
    # ---------------------------
    finishing_words = ["no", "none", "nothing", "no more", "done", "finished", "that's all"]
    normalized = text.lower().strip()

    user_finished = normalized in finishing_words

    # Firestore message saver
    def _save_message(db_client, uid, content, is_user, sid):
        user_chat_ref = db_client.collection("users").document(uid)
        messages_ref = user_chat_ref.collection("messages")

        msg_doc = {
            "content": content,
            "isUser": is_user,
            "timestamp": firestore.SERVER_TIMESTAMP,
            "sessionId": sid,
        }
        doc = messages_ref.document()
        doc.set(msg_doc)
        return doc.id

    # Save user message
    await run_in_threadpool(_save_message, db, user_id, text, True, session_id)

    # ---------------------------
    # If NOT finished → Ask for more
    # ---------------------------
    if not user_finished:
        bot_reply = "Alright, I’ve noted that. Do you have any other symptoms?"

        await run_in_threadpool(
            _save_message, db, user_id, bot_reply, False, session_id
        )

        return {
            "status": "collecting",
            "session_id": session_id,
            "symptoms": updated_symptoms,
            "message": bot_reply,
        }

    # ---------------------------
    # USER IS FINISHED → FINAL PREDICTION
    # ---------------------------
    combined_text = " ".join(updated_symptoms)
    feature_scores = list(score_symptoms_from_text(combined_text)["scores"].values())

    try:
        if load_model():
            pred = model_predict(feature_scores)
        else:
            pred = predict_from_features(feature_scores)
    except Exception:
        pred = predict_from_features(feature_scores)

    risk_score = float(pred["risk_score"])
    risk_percent = round(risk_score * 100, 1)
    risk_label = pred["risk_label"]

    final_reply = (
        f"Based on the symptoms you reported ({', '.join(updated_symptoms)}), "
        f"your estimated cancer risk is {risk_percent}%, which falls into the **{risk_label}** category.\n\n"
        "Please consult a qualified healthcare professional for proper medical evaluation."
    )

    # Save AI final message
    await run_in_threadpool(
        _save_message, db, user_id, final_reply, False, session_id
    )

    return {
        "status": "final",
        "session_id": session_id,
        "symptoms": updated_symptoms,
        "risk_percent": risk_percent,
        "risk_label": risk_label,
        "message": final_reply,
    }


# ---------------------------
# OTHER ROUTES (UNCHANGED)
# ---------------------------

@router.get("/history/{session_id}")
async def history(session_id: str, request: Request, ok: bool = Depends(require_firebase_auth)):
    user = request.state.user
    user_id = user.get("uid")

    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(status_code=403, detail="Not your session")

    answers = await run_in_threadpool(fetch_answers, session_id)
    return {"answers": answers}


@router.post("/reset/{session_id}")
async def reset(session_id: str, request: Request, ok: bool = Depends(require_firebase_auth)):
    user = request.state.user
    user_id = user.get("uid")

    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(status_code=403, detail="Not your session")

    await run_in_threadpool(delete_session, session_id)
    return {"status": "reset"}






'''from fastapi import APIRouter, Request, Depends, HTTPException, Query
from fastapi.responses import JSONResponse
from app.core.rate_limit import check_rate_limit
from app.core.utils import sanitize_text
from app.chatbot.logic import score_symptoms_from_text, analyze_message_with_rules, load_symptoms_data
from app.chatbot.inference_stub import predict_from_features
from app.chatbot.ai_connector import load_model, predict as model_predict
from app.database.models import create_session, save_answer, fetch_answers, delete_session, create_alert, get_session_owner
from starlette.concurrency import run_in_threadpool
from app.core.config import RULES_PATH, API_KEY
from app.core.config import SECRET_KEY
import uuid, json, datetime, logging
from app.core.firebase_config import initialize_firebase, get_firestore_db
from firebase_admin import firestore
from app.chatbot.ai_connector import load_model, predict as model_predict, is_loaded


from app.core.firebase_config import initialize_firebase

# Ensure Firebase Admin initializes once when API starts
try:
    initialize_firebase()
except Exception as e:
    print("🔥 Firebase failed to initialize on startup:", e)



# Configure logging

logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler('app.log'),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)

router = APIRouter()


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
        # Attach Firebase user info to request state
        request.state.user = {
            "uid": decoded.get("uid"),
            "email": decoded.get("email"),
            "claims": decoded
        }
        return True
    except Exception as e:
        logger.error(f"Firebase authentication failed: {str(e)}", exc_info=True)
        raise HTTPException(status_code=401, detail=f"Invalid Firebase token: {str(e)}")


@router.get("/suggestions")
async def get_suggestions(
    request: Request,
    query: str = Query(..., min_length=2, description="Partial symptom text to search for"),
    ok: bool = Depends(require_firebase_auth)
):
    
    # Rate limiting: 30 requests per minute per IP
    check_rate_limit(request, "30/minute")
    
    try:
        if len(query) < 2:
            return JSONResponse({"suggestions": []})
        
        data = load_symptoms_data()
        query_lower = query.lower().strip()
        suggestions = []
        seen_texts = set()  # Avoid duplicates
        
        # Search through all symptoms
        for sid, s in data.get("symptoms", {}).items():
            name = s.get("name", "")
            synonyms = s.get("synonyms", [])
            
            # Check if query matches symptom name
            if query_lower in name.lower() and name not in seen_texts:
                suggestions.append({
                    "id": sid,
                    "text": name,
                    "type": "symptom"
                })
                seen_texts.add(name)
            
            # Check synonyms
            for syn in synonyms:
                if query_lower in syn.lower() and syn not in seen_texts:
                    suggestions.append({
                        "id": sid,
                        "text": syn,
                        "type": "symptom"
                    })
                    seen_texts.add(syn)
        
        # Sort by relevance (exact matches first, then partial)
        def sort_key(item):
            text_lower = item["text"].lower()
            if text_lower.startswith(query_lower):
                return (0, len(text_lower))  # Exact prefix match, shorter first
            return (1, len(text_lower))  # Contains match, shorter first
        
        suggestions.sort(key=sort_key)
        
        # Return top 10 matches
        result = suggestions[:10]
        logger.info(f"Suggestion query '{query}' returned {len(result)} results")
        return JSONResponse({"suggestions": result})
    
    except Exception as e:
        logger.error(f"Error getting suggestions for query '{query}': {str(e)}", exc_info=True)
        return JSONResponse({"suggestions": [], "error": "Failed to get suggestions"})


@router.post("/start")
async def start(request: Request, ok: bool = Depends(require_firebase_auth)):
    # Rate limiting: 10 session starts per minute per IP
    check_rate_limit(request, "10/minute")
    try:
        payload = await request.json()
        user_id = payload.get("user_id")
        session_id = str(uuid.uuid4())
        # run DB write in threadpool to avoid blocking event loop
        await run_in_threadpool(create_session, session_id, user_id)
        logger.info(f"Session started: {session_id} for user: {user_id}")
        return JSONResponse({"session_id": session_id, "next": "welcome"})
    except Exception as e:
        logger.error(f"Error starting session: {str(e)}", exc_info=True)
        raise HTTPException(status_code=500, detail=f"Failed to start session: {str(e)}")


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
    # Rate limiting: 30 predictions per minute per IP
    check_rate_limit(request, "30/minute")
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
    # Use the real model if it loaded successfully
        if load_model():
            pred_result = model_predict(features)   # returns dict {risk_score, risk_label}
        else:
            # fallback stub
            pred_result = predict_from_features(features)

    except Exception as e:
        logger.exception("Model prediction failed; using fallback: %s", e)
        pred_result = predict_from_features(features)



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
    # Rate limiting: 20 messages per minute per IP
    check_rate_limit(request, "20/minute")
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
        logger.error(f"Failed to initialize Firestore: {str(e)}", exc_info=True)
        raise HTTPException(status_code=500, detail=f"Failed to initialize Firestore: {e}")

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

    # Build AI response text
    matched = scoring.get("matched") or []
    risk_label = pred_result.get("risk_label", "Unknown")
    risk_score = pred_result.get("risk_score", 0.0)
    
    ai_response_text = "Analysis complete. "
    if matched:
        ai_response_text += f"Symptoms detected: {', '.join(matched)}. "
    ai_response_text += f"Risk level: {risk_label}"
    if risk_score:
        ai_response_text += f" (score: {risk_score:.2f})"
    ai_response_text += ". Please consult a healthcare professional for accurate diagnosis."

    def _write_message_to_nested_collection(db_client, user_id, content, is_user, session_id_val):
        """
        Save message to users/{uid}/messages instead of chats/{uid}/messages.
            """
        user_chat_ref = db_client.collection("users").document(user_id)
        messages_ref = user_chat_ref.collection("messages")

        msg_doc = {
            "content": content,
            "isUser": is_user,
            "timestamp": firestore.SERVER_TIMESTAMP,
            "sessionId": session_id_val,
        }

        doc_ref = messages_ref.document()
        doc_ref.set(msg_doc)
        return doc_ref.id

    # Save user message
    try:
        user_msg_id = await run_in_threadpool(
            _write_message_to_nested_collection, db, user_id, text, True, session_id
        )
        logger.info(f"User message saved: {user_msg_id} for user: {user_id}")
    except Exception as e:
        logger.error(f"Failed to save user message for user {user_id}: {str(e)}", exc_info=True)
        raise HTTPException(status_code=500, detail=f"Failed to save user message: {e}")

    # Save AI response message
    try:
        ai_msg_id = await run_in_threadpool(
            _write_message_to_nested_collection, db, user_id, ai_response_text, False, session_id
        )
        logger.info(f"AI message saved: {ai_msg_id} for user: {user_id}")
    except Exception as e:
        # Log but don't fail the request if AI message save fails
        logger.warning(f"Failed to save AI message for user {user_id}: {str(e)}", exc_info=True)
        ai_msg_id = None

    # Persist prediction record (keep existing structure for predictions collection)
    def _write_prediction(db_client, collection, doc):
        ref = db_client.collection(collection).document()
        ref.set(doc)
        return ref.id

    pred_doc = {
        "userId": user_id,
        "sessionId": session_id,
        "chatId": user_msg_id,
        "symptoms": matched,
        "scores": scoring.get("scores") or {},
        "prediction": pred_result,
        "createdAt": firestore.SERVER_TIMESTAMP,
    }

    try:
        pred_id = await run_in_threadpool(_write_prediction, db, "predictions", pred_doc)
        logger.info(f"Prediction saved: {pred_id} for user: {user_id}")
    except Exception as e:
        logger.warning(f"Failed to save prediction for user {user_id}: {str(e)}", exc_info=True)
        pred_id = None

    response = {
        "chat_id": user_msg_id,
        "ai_message_id": ai_msg_id,
        "session_id": session_id,
        "prediction_id": pred_id,
        "scoring": scoring,
        "prediction": pred_result,
        "message": ai_response_text,  # Include AI response in response
        "next": "continue",
    }

    # Check simple rules and create alert if needed
    try:
        action = analyze_message_with_rules([{"question_id": "free_text", "answer": text}])
        if action and isinstance(action, str) and "emerg" in action.lower():
            try:
                await run_in_threadpool(create_alert, user_id, session_id, action, f"Rule from /message: {action}")
                logger.warning(f"Emergency alert created for user {user_id}: {action}")
            except Exception as e:
                logger.error(f"Failed to create alert for user {user_id}: {str(e)}", exc_info=True)
            response["action"] = action.lower()
    except Exception as e:
        logger.error(f"Error analyzing rules for user {user_id}: {str(e)}", exc_info=True)

    return JSONResponse(response)

'''