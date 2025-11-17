from fastapi import APIRouter
from fastapi.responses import JSONResponse

router = APIRouter()

# NOTE: All authentication is handled by Firebase Auth (frontend).
# No local authentication endpoints. 
# Backend validates Firebase ID tokens in require_api_key dependency.

@router.get("/health")
async def health():
    """Health check endpoint (no auth required)."""
    return JSONResponse({"status": "ok", "auth": "Firebase ID token required for chatbot endpoints"})
