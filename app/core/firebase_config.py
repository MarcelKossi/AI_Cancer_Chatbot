"""Firebase configuration and initialization.

This helper supports two modes:
- Production: use a service account JSON pointed by FIREBASE_CREDENTIALS_PATH
- Local development: connect to Firestore Emulator when FIREBASE_EMULATOR_HOST
  or FIREBASE_EMULATOR_ENABLED is set.

The emulator mode allows local development without access to the real project's
service account (useful when you can't access the Firebase console).
"""
import os
from typing import Optional

import firebase_admin
from firebase_admin import credentials, initialize_app, firestore
from dotenv import load_dotenv

# Load environment variables
load_dotenv()


def initialize_firebase() -> firebase_admin.App:
    """Initialize Firebase Admin SDK.

    Behaviour:
    - If FIREBASE_EMULATOR_ENABLED or FIREBASE_EMULATOR_HOST is set, the function
      initializes the Admin SDK without credentials and expects the Firestore
      emulator to be running (set FIRESTORE_EMULATOR_HOST accordingly).
    - Otherwise, it requires FIREBASE_CREDENTIALS_PATH to point to a valid
      service account JSON file.
    """
    use_emulator = bool(os.getenv("FIREBASE_EMULATOR_ENABLED") or os.getenv("FIREBASE_EMULATOR_HOST"))

    if use_emulator:
        # When using emulator we can initialize the app without credentials.
        # Make sure the FIRESTORE_EMULATOR_HOST env var is set so client() talks to the emulator.
        emulator_host = os.getenv("FIREBASE_EMULATOR_HOST")
        if emulator_host:
            os.environ.setdefault("FIRESTORE_EMULATOR_HOST", emulator_host)
        # Initialize app once
        if not firebase_admin._apps:
            initialize_app()
        return firebase_admin.get_app()

    # Production path: require service account JSON
    cred_path = os.getenv("FIREBASE_CREDENTIALS_PATH")
    if not cred_path or not os.path.exists(cred_path):
        raise ValueError(
            "FIREBASE_CREDENTIALS_PATH is not set or file not found. "
            "If you don't have access to the service account, consider using the "
            "Firestore Emulator locally by setting FIREBASE_EMULATOR_ENABLED=1."
        )

    if not firebase_admin._apps:
        cred = credentials.Certificate(cred_path)
        initialize_app(cred)

    return firebase_admin.get_app()


def get_firestore_db() -> firestore.Client:
    """Return a Firestore client (connected to emulator if configured)."""
    try:
        return firestore.client()
    except Exception as e:
        raise RuntimeError(f"Failed to get Firestore client: {e}")