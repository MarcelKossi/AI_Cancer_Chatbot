from fastapi import APIRouter
from fastapi.responses import JSONResponse

router = APIRouter()

@router.get("/health")
async def health():
    """Health check endpoint (no auth required)."""
    return JSONResponse({"status": "ok"})
