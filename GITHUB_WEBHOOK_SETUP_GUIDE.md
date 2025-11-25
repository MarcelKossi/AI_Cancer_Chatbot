# 🔄 GitHub Webhook - Guide Étape par Étape

## 📋 Vue d'Ensemble du Flux

```
Frontend Developer               TOI (Backend)
      ↓                               ↓
Modifie le code              Attends les changements
      ↓                               
Git push origin main         GitHub Actions lancée
      ↓                               ↓
GitHub Actions:              Webhook déclenché
- Build frontend             ↓
- Test frontend              Ton backend reçoit signal
- Créer artifact             ↓
      ↓                      Git pull automatique()
Upload artifact              ↓
      ↓                      App redémarrée
Notifier Webhook             ↓
      ↓                      ✅ Nouvelle version active
Webhook POST                 
      ↓
Ton Backend reçoit
      ↓
git pull origin main
      ↓
flutter pub get (optionnel)
      ↓
✅ Frontend Synchronisé
```

---

## 👨‍💼 RÔLE 1 : Frontend Developer

### **Étape 1 : Fork/Clone le Repository**

```bash
git clone https://github.com/MarcelKossi/AI_Cancer_Chatbot.git
cd AI_Cancer_Chatbot
```

### **Étape 2 : Créer une Branche de Développement**

```bash
# Créer une branche pour les modifications frontend
git checkout -b feature/frontend-updates

# OU rester sur main si travail direct
git checkout main
```

### **Étape 3 : Faire les Modifications Frontend**

Exemple de modifications :
```bash
# Modifier les fichiers
vim app/frontend/aicancer/lib/chatbot/screens/chat_screen.dart
# ou via VS Code

# Résultat: fichiers modifiés dans app/frontend/
```

### **Étape 4 : Commit les Modifications**

```bash
# Voir les fichiers modifiés
git status

# Ajouter les modifications
git add app/frontend/

# Vérifier ce qui va être commité
git diff --cached

# Commiter avec message clair
git commit -m "Feature: Update chat UI with new welcome modal
- Added animated welcome screen
- Improved message display
- Fixed FAB positioning on Android"
```

### **Étape 5 : Push sur GitHub (LA PARTIE IMPORTANTE)**

```bash
# Push sur la branche
git push origin feature/frontend-updates

# OU si tu travailles sur main:
git push origin main
```

**⚠️ C'EST ICI QUE LE WEBHOOK SE DÉCLENCHE !**

### **Étape 6 : Créer une Pull Request (Si Branche de Dev)**

Si tu as utilisé une branche `feature/frontend-updates` :

1. Aller sur GitHub → `https://github.com/MarcelKossi/AI_Cancer_Chatbot`
2. Voir le message "Compare & pull request"
3. Cliquer "Create Pull Request"
4. Remplir la description
5. Cliquer "Merge pull request"

**OU directement push sur main (plus simple) :**
```bash
git push origin main  # Déclenche le webhook immédiatement
```

### **Étape 7 : Vérifier que le Backend a Reçu**

Demander au backend dev :
- "T'as bien reçu la notification ?"
- "Le code a été synchronisé ?"

---

## 🧑‍💻 RÔLE 2 : TOI (Backend Developer)

### **Phase 1 : Configuration Initiale (Une Seule Fois)**

#### **Étape 1.1 : Créer un Endpoint Webhook**

Éditer `app/main.py` ou créer `app/routes/webhook_routes.py` :

```python
from fastapi import APIRouter, Header, Request, HTTPException
import hmac
import hashlib
import subprocess
import os
from datetime import datetime

router = APIRouter()

# Secret configuré dans GitHub (voir plus bas)
GITHUB_WEBHOOK_SECRET = os.getenv("GITHUB_WEBHOOK_SECRET", "votre-secret-secret")

@router.post("/webhooks/github/frontend-update")
async def github_frontend_webhook(
    request: Request,
    x_hub_signature_256: str = Header(None)
):
    """
    Reçoit les notifications GitHub quand le frontend est pushé.
    Synchronise automatiquement le code et redémarre l'app si nécessaire.
    """
    
    payload = await request.body()
    
    # ✅ Étape 1: Vérifier que c'est bien GitHub qui appelle
    if not verify_github_signature(payload, x_hub_signature_256):
        print("❌ Webhook signature invalid!")
        raise HTTPException(status_code=401, detail="Invalid signature")
    
    print("✅ Webhook signature verified!")
    
    data = await request.json()
    
    # ✅ Étape 2: Vérifier que c'est un push sur 'main'
    if data.get("ref") != "refs/heads/main":
        print(f"ℹ️ Ignoring push to branch: {data.get('ref')}")
        return {"status": "ignored", "reason": "Not on main branch"}
    
    # ✅ Étape 3: Vérifier que c'est un changement frontend
    commits = data.get("commits", [])
    frontend_changed = any(
        any(file.startswith("app/frontend/") for file in commit.get("modified", []) + commit.get("added", []) + commit.get("removed", []))
        for commit in commits
    )
    
    if not frontend_changed:
        print("ℹ️ No frontend changes detected")
        return {"status": "ignored", "reason": "No frontend changes"}
    
    print(f"🔄 Frontend change detected! {len(commits)} commit(s)")
    
    # ✅ Étape 4: Synchroniser le code
    try:
        print("📥 Pulling latest frontend code...")
        result = subprocess.run(
            ["git", "pull", "origin", "main"],
            cwd=os.getcwd(),
            capture_output=True,
            text=True,
            timeout=30
        )
        
        if result.returncode != 0:
            print(f"❌ Git pull failed: {result.stderr}")
            return {"status": "error", "message": "Git pull failed"}
        
        print(f"✅ Git pull successful!\n{result.stdout}")
        
        # ✅ Étape 5: Optionnel - Mettre à jour les dépendances Flutter
        print("📦 Updating Flutter dependencies...")
        flutter_result = subprocess.run(
            ["flutter", "pub", "get"],
            cwd="app/frontend/aicancer",
            capture_output=True,
            text=True,
            timeout=60
        )
        
        if flutter_result.returncode == 0:
            print("✅ Flutter dependencies updated!")
        else:
            print(f"⚠️ Flutter update warning: {flutter_result.stderr}")
        
        # Log du succès
        timestamp = datetime.now().isoformat()
        with open("frontend_sync_log.txt", "a") as f:
            f.write(f"[{timestamp}] ✅ Frontend synchronized successfully\n")
        
        return {
            "status": "success",
            "message": "Frontend synchronized",
            "commits": len(commits),
            "timestamp": timestamp
        }
        
    except subprocess.TimeoutExpired:
        return {"status": "error", "message": "Git pull timeout"}
    except Exception as e:
        print(f"❌ Error: {e}")
        return {"status": "error", "message": str(e)}

def verify_github_signature(payload: bytes, signature: str) -> bool:
    """
    Vérifie que le webhook vient bien de GitHub.
    GitHub signe chaque payload avec HMAC-SHA256.
    """
    if not signature:
        return False
    
    # Format: sha256=<hash>
    expected_signature = "sha256=" + hmac.new(
        GITHUB_WEBHOOK_SECRET.encode(),
        payload,
        hashlib.sha256
    ).hexdigest()
    
    # Comparaison sécurisée pour éviter timing attacks
    return hmac.compare_digest(signature, expected_signature)

@router.get("/frontend/sync-status")
async def get_sync_status():
    """Endpoint pour vérifier l'état de la dernière synchronisation"""
    try:
        with open("frontend_sync_log.txt", "r") as f:
            lines = f.readlines()
        
        last_sync = lines[-1] if lines else "Never synced"
        
        return {
            "last_sync": last_sync,
            "total_syncs": len(lines)
        }
    except FileNotFoundError:
        return {"last_sync": "Never synced", "total_syncs": 0}
```

#### **Étape 1.2 : Intégrer le Router dans main.py**

```python
from fastapi import FastAPI
from app.routes import webhook_routes

app = FastAPI()

# Inclure le router webhook
app.include_router(webhook_routes.router, tags=["webhooks"])

@app.get("/")
async def root():
    return {"message": "AI Cancer Chatbot Backend"}
```

#### **Étape 1.3 : Créer le Secret GitHub**

**Sur ta machine locale :**
```bash
# Générer un secret aléatoire sécurisé
python3 -c "import secrets; print(secrets.token_urlsafe(32))"

# Exemple output:
# GH_Webhook_Secret_1234567890abcdefg

# Copier ce secret - tu en auras besoin
```

**Ajouter au fichier `.env` :**
```bash
GITHUB_WEBHOOK_SECRET=GH_Webhook_Secret_1234567890abcdefg
```

**Charger dans le code :**
```python
from dotenv import load_dotenv
load_dotenv()

GITHUB_WEBHOOK_SECRET = os.getenv("GITHUB_WEBHOOK_SECRET")
```

#### **Étape 1.4 : Rendre le Backend Accessible Publiquement**

Le webhook GitHub doit accéder à ton backend via Internet.

**Options :**

**Option A : Ngrok (Développement Local)**
```bash
# Installer ngrok
# https://ngrok.com/download

# Exposer ton backend
ngrok http 8000

# Output:
# Forwarding  https://abc123def456.ngrok.io -> http://localhost:8000

# Note l'URL: https://abc123def456.ngrok.io
```

**Option B : Déployer sur Cloud**
- AWS EC2
- Google Cloud Run
- Heroku
- Azure App Service
- DigitalOcean

**Option C : VPS avec IP Fixe**
```
https://tonip-fixe.com:8000/webhooks/github/frontend-update
```

---

### **Phase 2 : Configuration GitHub Webhook**

#### **Étape 2.1 : Aller sur GitHub Settings**

1. Aller sur : `https://github.com/MarcelKossi/AI_Cancer_Chatbot`
2. Cliquer sur ⚙️ **Settings** (en haut à droite)
3. Dans le menu gauche, cliquer sur **Webhooks**

#### **Étape 2.2 : Créer le Webhook**

Cliquer sur **"Add webhook"** (bouton vert)

Remplir les champs :

```
┌─────────────────────────────────────────┐
│ Add webhook                             │
├─────────────────────────────────────────┤
│                                         │
│ Payload URL *                           │
│ ┌─────────────────────────────────────┐ │
│ │ https://abc123.ngrok.io/webhooks/   │ │
│ │ github/frontend-update              │ │
│ └─────────────────────────────────────┘ │
│                                         │
│ Content type *                          │
│ ○ application/x-www-form-urlencoded    │
│ ● application/json ✓                    │
│                                         │
│ Secret *                                │
│ ┌─────────────────────────────────────┐ │
│ │ GH_Webhook_Secret_1234567890abcdefg│ │
│ └─────────────────────────────────────┘ │
│                                         │
│ SSL verification                        │
│ ☑ Enable SSL verification               │
│                                         │
│ Which events would you like to trigger? │
│ ○ Just the push event                   │
│ ○ Send me everything                    │
│ ● Let me select individual events ✓    │
│   ☑ Pushes                              │
│                                         │
│ ☑ Active                                │
│                                         │
│ [Add webhook]                           │
└─────────────────────────────────────────┘
```

**Détails des champs :**

| Champ | Valeur |
|-------|--------|
| **Payload URL** | `https://tonurl.com/webhooks/github/frontend-update` |
| **Content type** | `application/json` |
| **Secret** | `GH_Webhook_Secret_1234567890abcdefg` |
| **SSL verification** | ✅ Activé |
| **Events** | Push events ✅ |
| **Active** | ✅ Oui |

#### **Étape 2.3 : Vérifier le Configuration**

Après avoir créé le webhook :
1. GitHub affiche une liste des deliveries récentes
2. Si les tests passent → ✅ Vert
3. Si erreur → ❌ Rouge (vérifier les logs du backend)

---

### **Phase 3 : Utilisation Normale (Chaque Jour)**

#### **Étape 3.1 : Frontend Developer Push**

```bash
# Dev frontend
git add app/frontend/
git commit -m "Update: New feature"
git push origin main
```

#### **Étape 3.2 : GitHub Actions Lance**

GitHub détecte le push → déclenche le webhook automatiquement

#### **Étape 3.3 : Ton Backend Reçoit**

Tes logs backend affichent :
```
✅ Webhook signature verified!
🔄 Frontend change detected! 2 commit(s)
📥 Pulling latest frontend code...
✅ Git pull successful!
📦 Updating Flutter dependencies...
✅ Flutter dependencies updated!
✅ Frontend synchronized successfully
```

#### **Étape 3.4 : Vérifier la Synchro**

```bash
# Chez toi (backend)
curl http://localhost:8000/frontend/sync-status

# Response:
{
  "last_sync": "[2025-11-17T14:30:15.123456] ✅ Frontend synchronized successfully",
  "total_syncs": 5
}
```

---

## 🔄 Flux Complet Détaillé

### **Scénario : Frontend Dev Ajoute une Nouvelle Feature**

```
JOUR: Lundi 9:00 AM
TIME: 09:00
════════════════════════════════════════════════════════════════

👨‍💼 FRONTEND DEV
   ├─ Ouvre app/frontend/aicancer/lib/chatbot/screens/chat_screen.dart
   ├─ Ajoute une nouvelle fonction: showCustomNotification()
   ├─ Teste sur son émulateur local
   ├─ git add app/frontend/
   ├─ git commit -m "Feature: Add notification system"
   └─ git push origin main
      └─ ⏱️ PUSH DÉCLENCHE LE WEBHOOK

════════════════════════════════════════════════════════════════
TIME: 09:01 (GitHub)
GitHub reçoit le push
   └─ Détecte: fichiers dans app/frontend/ modifiés
      └─ DÉCLENCHE LE WEBHOOK

════════════════════════════════════════════════════════════════
TIME: 09:02 (Ton Backend)
Ton backend reçoit le POST request:

POST /webhooks/github/frontend-update HTTP/1.1
Host: tonurl.com
X-Hub-Signature-256: sha256=abc123def456
Content-Type: application/json

{
  "ref": "refs/heads/main",
  "commits": [
    {
      "modified": ["app/frontend/aicancer/lib/chatbot/screens/chat_screen.dart"],
      "message": "Feature: Add notification system"
    }
  ]
}

📥 Backend vérifie la signature
✅ Signature valide!

🔄 Backend exécute:
   ├─ git pull origin main
   ├─ flutter pub get
   └─ ✅ Frontend synchronisé!

📝 Logs:
   [09:02:15] ✅ Webhook signature verified!
   [09:02:15] 🔄 Frontend change detected! 1 commit(s)
   [09:02:16] 📥 Pulling latest frontend code...
   [09:02:17] ✅ Git pull successful!
   [09:02:18] 📦 Updating Flutter dependencies...
   [09:02:20] ✅ Flutter dependencies updated!

════════════════════════════════════════════════════════════════
TIME: 09:03 (Frontend Dev Check)

Frontend Dev peut vérifier que ça marche:
$ curl http://localhost:8000/frontend/sync-status
{
  "last_sync": "[2025-11-17T09:02:20] ✅ Frontend synchronized",
  "total_syncs": 12
}

✅ SUCCESS! Le nouveau code a été synchronisé!

Tu relances flutter run et les modifications sont visibles!
```

---

## 📋 Checklist Setup (Une Seule Fois)

### **TOI (Backend Developer)**

- [ ] Créer endpoint webhook dans `app/routes/webhook_routes.py`
- [ ] Importer le router dans `app/main.py`
- [ ] Générer un secret sécurisé
- [ ] Ajouter secret dans `.env`
- [ ] Exposer le backend publiquement (ngrok ou cloud)
- [ ] Créer le webhook GitHub
- [ ] Tester le webhook avec un push de test
- [ ] Vérifier les logs
- [ ] Mettre à jour la documentation

### **FRONTEND DEVELOPER**

- [ ] Rien à faire pour le setup! 🎉
- [ ] Continuer à faire `git push origin main` normalement
- [ ] C'est tout!

---

## ⚠️ Troubleshooting

### **Webhook n'est pas déclenché**

```bash
# Vérifier que le repo est publiquement accessible
# GitHub → Settings → Webhooks → Voir l'URL

# Vérifier que le backend est accessible
curl -X POST https://tonurl.com/webhooks/github/frontend-update \
  -H "Content-Type: application/json" \
  -d '{"test": "payload"}'

# Doit retourner une réponse (même erreur 401 est OK)
```

### **Erreur: "Invalid signature"**

```bash
# Vérifier que le secret dans GitHub ==
# GITHUB_WEBHOOK_SECRET dans ton code

# Régénérer le secret:
python3 -c "import secrets; print(secrets.token_urlsafe(32))"

# Mettre à jour dans:
# 1. .env file
# 2. GitHub Settings → Webhooks
```

### **Git pull fail**

```bash
# Vérifier que git est installé
git --version

# Vérifier que le chemin est correct dans le code
# subprocess.run(["git", "pull", ...], cwd=os.getcwd())

# Tester manuellement
cd /path/to/repo
git pull origin main
```

### **Endpoint non accessible de GitHub**

```bash
# Si utilisant ngrok:
# ngrok crée un tunnel exposé publiquement
# URL: https://abc123.ngrok.io/...

# Vérifier que ngrok est lancé:
ngrok http 8000

# Si déploié sur cloud:
# Vérifier que firewall autorise port 443 (HTTPS)
# GitHub ne peut pas accéder en HTTP non-sécurisé
```

---

## 🎯 Résumé des Rôles

### **Frontend Developer (Simple)**
```
Fait ce qu'il faisait avant:
git add app/frontend/
git commit -m "message"
git push origin main
✅ C'est tout! Le backend se sync automatiquement
```

### **Backend Developer (Toi)**
```
Configuration (une fois):
1. Créer endpoint webhook
2. Générer secret
3. Créer webhook GitHub
4. Tester

Utilisation (toujours):
- Rien à faire! 🎉
- Les changements frontend arrivent auto
- Relancer flutter run quand tu veux
```

---

## ✨ Résultat Final

```
Frontend Dev fait un changement
         ↓ (git push)
Webhook déclenché automatiquement
         ↓
Ton backend reçoit notification
         ↓
git pull + flutter pub get
         ↓
✅ Nouveau code disponible localement
```

**Plus besoin de demander, plus besoin d'attendre!** 🚀
