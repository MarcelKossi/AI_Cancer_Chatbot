🧠 AI Cancer Chatbot — FastAPI Version
📋 Description

AI Cancer Chatbot is a simulated medical API built with FastAPI.
It allows users to:

send and analyze symptom messages,

receive simulated AI-based diagnostic responses (via inference_stub.py),

store all conversations in a SQLite database,

manage users with secure JWT authentication,

and ensure safety using CORS and modern password hashing practices.

This project demonstrates a modular, production-ready API architecture that can easily evolve into a real medical AI assistant.

🏗️ Project Architecture
AI_Cancer_Chatbot/
│
├── app/
│   ├── main.py                         # FastAPI entry point
│   ├── core/
│   │   ├── config.py                   # Global configuration and constants
│   │   ├── jwt_utils.py                # JWT generation and validation helpers
│   │   └── utils.py                    # Utility and helper functions
│   │
│   ├── database/
│   │   ├── db.py                       # SQLite connection and table creation
│   │   └── models.py                   # ORM table definitions
│   │
│   ├── chatbot/
│   │   ├── logic.py                    # Core chatbot logic
│   │   ├── symptoms_data.yaml          # Simulated symptoms and diagnoses dataset
│   │   ├── inference_stub.py           # Mock AI inference responses
│   │   └── ai_connector.py             # Placeholder for future AI model integration
│   │
│   ├── routes/
│   │   ├── chatbot_routes.py           # Chatbot API routes (/chat, /history, /reset)
│   │   └── user_routes.py              # User management routes (register, login)
│   │
│   ├── frontend/
│   │   └── placeholder/                # Reserved folder for future frontend
│   │
│   └── __init__.py
│
├── migrate_add_session_token.py        # DB migration script (adds session_token column)
├── chatbot.db                          # SQLite database (auto-generated)
├── requirements.txt                    # Project dependencies
├── .gitignore                          # Files and directories excluded from Git
└── README.md                           # This documentation