"""
Entry script to run the FastAPI backend using Uvicorn.
Usage:
    python run.py
"""
import uvicorn

from app.main import app


if __name__ == "__main__":
    # Run with Uvicorn for development; in production use gunicorn/uvicorn workers
    uvicorn.run("app.main:app", host="0.0.0.0", port=8000, reload=True)
