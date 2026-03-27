from fastapi import APIRouter, Request, Depends, HTTPException, Query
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


def require_api_key(request: Request) -> bool:
    """Optional API key auth.

    If `API_KEY` is set, requests must include `X-API-Key: <value>`.
    If not set, the dependency becomes a no-op (useful for local dev).
    """
    if not API_KEY:
        return True

    header_value = request.headers.get("x-api-key") or request.headers.get("X-API-Key")
    if not header_value or header_value != API_KEY:
        raise HTTPException(status_code=401, detail="Unauthorized")
    return True


@router.get("/suggestions")
async def get_suggestions(
    request: Request,
    query: str = Query(..., min_length=2, description="Partial symptom text to search for"),
    ok: bool = Depends(require_api_key)
):
    """Get symptom suggestions based on partial query text.
    
    Returns up to 10 matching symptoms from symptoms_data.yaml.
    Searches through symptom names and synonyms.
    Rate limit: 30 requests per minute per IP.
    """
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
async def start(request: Request, ok: bool = Depends(require_api_key)):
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
async def history(session_id: str, request: Request, ok: bool = Depends(require_api_key)):
    """Retrieve answer history for a session."""
    answers = await run_in_threadpool(fetch_answers, session_id)
    return JSONResponse({"answers": answers})


@router.post("/reset/{session_id}")
async def reset(session_id: str, request: Request, ok: bool = Depends(require_api_key)):
    """Reset a session (delete all answers and the session record)."""
    await run_in_threadpool(delete_session, session_id)
    return JSONResponse({"status": "reset"})



@router.post("/message")
async def message_endpoint(request: Request, ok: bool = Depends(require_api_key)):
    # Rate limiting: 20 messages per minute per IP
    check_rate_limit(request, "20/minute")
    """Accept a user chat message and return scoring/prediction.

    Persistence is handled by the current DB layer (PostgreSQL/SQLite depending
    on deployment).
    """
    payload = await request.json()
    text = sanitize_text(payload.get("message") or payload.get("text") or "")
    if not text:
        raise HTTPException(status_code=400, detail="message/text is required")

    user_id = payload.get("user_id")
    session_id = payload.get("session_id") or str(uuid.uuid4())
    try:
        await run_in_threadpool(create_session, session_id, user_id)
    except Exception:
        # Session persistence is optional for this endpoint.
        pass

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

    response = {
        "session_id": session_id,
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

