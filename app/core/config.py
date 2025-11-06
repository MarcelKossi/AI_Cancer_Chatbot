import os

BASE_DIR = os.path.dirname(os.path.dirname(__file__))  # path to app/
DB_PATH = os.environ.get("DB_PATH", os.path.join(BASE_DIR, "database", "chatbot.db"))
FLOW_PATH = os.environ.get("FLOW_PATH", os.path.join(os.path.dirname(BASE_DIR), "flow_cancer_survivor.json"))
SECRET_KEY = os.environ.get("SECRET_KEY", "change_this_secret_in_prod")
RULES_PATH = os.environ.get("RULES_PATH", os.path.join(BASE_DIR, "utiles", "rules.yaml"))
MODEL_JOBLIB_PATH = os.environ.get("MODEL_JOBLIB_PATH", os.path.join(BASE_DIR, "chatbot", "model", "cancer_model.joblib"))
MODEL_PKL_PATH = os.environ.get("MODEL_PKL_PATH", os.path.join(BASE_DIR, "chatbot", "model", "cancer_model.pkl"))
API_KEY = os.environ.get("API_KEY", None)
