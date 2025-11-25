from fastapi import FastAPI
from fastapi.responses import JSONResponse
from fastapi.middleware.cors import CORSMiddleware
from app.database.db import init_db
from app.chatbot.ai_connector import load_model, logger

from app.core.firebase_config import initialize_firebase

def create_app() -> FastAPI:
    app = FastAPI(title="AI Cancer Chatbot API")

    # CORS
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.on_event("startup")
    async def startup_event():
        # Initialize database
        init_db()

        # Initialize Firebase
        try:
            initialize_firebase()
            logger.info("Firebase initialized at startup.")
        except Exception as e:
            logger.warning(f"Firebase init failed: {e}")

        # Load model
        try:
            loaded = load_model()
            if loaded:
                logger.info("ML model loaded at startup.")
            else:
                logger.warning("Model not found. Fallback active.")
        except Exception as e:
            logger.error(f"Model load error: {e}")

    # Routers
    from app.routes.chatbot_routes import router as chatbot_router
    from app.routes.users_routes import router as users_router

    app.include_router(chatbot_router, prefix="/chatbot")
    app.include_router(users_router, prefix="/user")

    @app.get("/")
    async def root():
        return JSONResponse({"status": "ok", "msg": "AI Cancer API running"})

    return app

app = create_app()















'''from fastapi import FastAPI
from fastapi.responses import JSONResponse
from app.database.db import init_db
import os
from fastapi.middleware.cors import CORSMiddleware


def create_app() -> FastAPI:
    """Create and configure FastAPI application."""
    app = FastAPI(title="AI Cancer Chatbot API")

    # CORS config - allow origins from env if provided (comma separated), otherwise allow localhost and localhost:3000
    origins_env = os.environ.get("CORS_ORIGINS", "http://localhost,http://127.0.0.1")
    allow_origins = [o.strip() for o in origins_env.split(",") if o.strip()]
    app.add_middleware(
        CORSMiddleware,
        allow_origins=allow_origins or ["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # initialize DB at startup
    @app.on_event("startup")
    async def startup_event():
        init_db()

    # include routers
    from app.routes.chatbot_routes import router as chatbot_router
    from app.routes.users_routes import router as user_router

    app.include_router(chatbot_router, prefix="/chatbot")
    app.include_router(user_router, prefix="/user")

    @app.get("/")
    async def root():
        return JSONResponse({"message": "AI Cancer Chatbot API (FastAPI) is running"})

    return app


# export app instance for uvicorn
app = create_app()
'''