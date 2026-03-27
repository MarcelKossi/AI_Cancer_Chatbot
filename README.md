AI Cancer Chatbot

Flutter app + FastAPI backend for a health-oriented chatbot demo.

**Repo structure**

- `frontend/` — Flutter application (mobile + web)
- `backend/` — FastAPI backend (Python)
- `docs/` — guides, reports, and technical notes

**Quick start (backend)**

```bash
cd backend
python -m pip install -r requirements.txt
python app/run.py
```

Backend runs on `http://localhost:8000` (Swagger at `/docs`).

**Quick start (frontend)**

```bash
cd frontend
flutter pub get
flutter run
```

For web builds:

```bash
cd frontend
flutter build web --release
```

Then serve `frontend/build/web` (or use `frontend/serve_web.bat` / `frontend/serve_web.sh`).

**Credentials / secrets**

- Do not commit `.env` files or database credentials.
- Use `backend/.env.example` as a starting point.

**Docs**

Start here: `docs/README.md`.