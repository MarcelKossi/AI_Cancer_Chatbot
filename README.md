# 🤖 AI_Cancer_Chatbot
Chatbot médical intelligent simulant un diagnostic préliminaire basé sur les symptômes du patient, à l’aide d’un moteur de règles avancé (YAML) et d’une base SQLite.

---

## 🚀 1. Description du projet

**AI_Cancer_Chatbot** est une API Flask prête à l’emploi conçue pour :
- Identifier et analyser les symptômes décrits par un utilisateur ;
- Fournir une réponse intelligente (basée sur un modèle IA simulé) ;
- Stocker l’historique des interactions dans une base **SQLite** locale ;
- Servir de backend à un frontend (React ou autre) hébergé séparément.

L’architecture est entièrement **modulaire et évolutive**, prête à accueillir un vrai modèle d’IA dans `app/chatbot/ai_connector.py`.

---

## 🧱 2. Structure du projet

```bash
AI_Cancer_Chatbot/
│
├── app/
│   ├── main.py                  # Point d'entrée principal Flask
│   ├── core/
│   │   ├── config.py            # Configuration globale
│   │   └── utils.py             # Fonctions utilitaires
│   │
│   ├── database/
│   │   ├── db.py                # Connexion et initialisation SQLite
│   │   └── models.py            # Tables de l'application
│   │
│   ├── chatbot/
│   │   ├── __init__.py
│   │   ├── logic.py             # Moteur logique intelligent (lecture YAML)
│   │   ├── symptoms_data.yaml   # Base des symptômes et pathologies
│   │   ├── inference_stub.py    # Simulation IA (réponses dynamiques)
│   │   └── ai_connector.py      # (placeholder pour future IA réelle)
│   │
│   ├── routes/
│   │   ├── __init__.py
│   │   ├── chatbot_routes.py    # Routes du chatbot
│   │   └── user_routes.py       # Routes futures utilisateurs
│   │
│   └── frontend/
│       └── placeholder/         # Répertoire prévu pour le front GitHub
│
├── requirements.txt
├── run.py                       # Fichier de lancement
└── README.md
