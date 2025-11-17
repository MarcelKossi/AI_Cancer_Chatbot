# 🔒 Analyse de Sécurité - Accès aux Données

## ⚠️ PROBLÈME CRITIQUE IDENTIFIÉ

### Endpoints Vulnérables

**Endpoints affectés :**
- `GET /chatbot/history/{session_id}`
- `POST /chatbot/reset/{session_id}`

### 🔴 Vulnérabilité : IDOR (Insecure Direct Object Reference)

```python
@router.get("/history/{session_id}")
async def history(session_id: str, ok: bool = Depends(require_firebase_auth)):
    # ❌ PROBLÈME: Ne vérifie pas que l'utilisateur authentifié
    #    est propriétaire de cette session_id
    answers = await run_in_threadpool(fetch_answers, session_id)
    return JSONResponse({"answers": answers})

@router.post("/reset/{session_id}")
async def reset(session_id: str, ok: bool = Depends(require_firebase_auth)):
    # ❌ PROBLÈME: N'importe quel utilisateur authentifié peut
    #    supprimer n'importe quelle session (s'il connaît l'UUID)
    await run_in_threadpool(delete_session, session_id)
    return JSONResponse({"status": "reset"})
```

### 🎯 Scénario d'Attaque

```
Utilisateur A (Firebase UID: user-123)
    ↓
    Connaît que Utilisateur B a une session: "session-xyz-999"
    (Par guess, brute force, ou interception)
    ↓
    Appel: GET /chatbot/history/session-xyz-999
    Header: Authorization: Bearer <user-123-token>
    ↓
    ✅ Requête acceptée par require_firebase_auth (token valide)
    ✅ Aucune vérification que session-xyz-999 appartient à user-123
    ↓
    ❌ ACCÈS AUTORISÉ aux données privées d'un autre utilisateur
    ↓
    Réponse:
    {
        "answers": [
            {"question_id": "free_text", "answer_json": {...}, "created_at": "..."},
            ...
        ]
    }
```

---

## 📊 État Actuel vs Sécurisé

### État Actuel (VULNÉRABLE)

| Endpoint | Authentification | Vérification Propriété | Risque |
|----------|-----------------|----------------------|--------|
| `/chatbot/message` | ✅ Firebase token | ✅ Sauvegarde avec userId automatique | ✅ Sûr |
| `/chatbot/history/{session_id}` | ✅ Firebase token | ❌ **AUCUNE** | 🔴 **CRITIQUE** |
| `/chatbot/reset/{session_id}` | ✅ Firebase token | ❌ **AUCUNE** | 🔴 **CRITIQUE** |
| `/chatbot/start` | ✅ Firebase token | ✅ Crée session pour user actuel | ✅ Sûr |

### État Sécurisé (À IMPLÉMENTER)

Les endpoints doivent vérifier que `session_id` appartient à `request.state.user.uid` :

```python
@router.get("/history/{session_id}")
async def history(session_id: str, ok: bool = Depends(require_firebase_auth)):
    user_id = request.state.user.get("uid")
    
    # ✅ VÉRIFICATION : La session appartient-elle à cet utilisateur?
    # Option 1: Vérifier en SQLite
    session_owner = get_session_owner(session_id)
    if session_owner != user_id:
        raise HTTPException(status_code=403, detail="Access denied")
    
    # Option 2: Vérifier en Firestore (recommandé)
    session_doc = db.collection("sessions").document(session_id).get()
    if not session_doc.exists or session_doc.get("userId") != user_id:
        raise HTTPException(status_code=403, detail="Access denied")
    
    answers = await run_in_threadpool(fetch_answers, session_id)
    return JSONResponse({"answers": answers})
```

---

## 🔐 Comment Firestore Sécurise les Données

### Firestore Security Rules (Implémentée par le Backend)

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Chats: Seulement le propriétaire peut lire/écrire
    match /chats/{document=**} {
      allow read: if request.auth.uid == resource.data.userId;
      allow write: if request.auth.uid == request.resource.data.userId;
    }
    
    // Predictions: Seulement le propriétaire peut lire/écrire
    match /predictions/{document=**} {
      allow read: if request.auth.uid == resource.data.userId;
      allow write: if request.auth.uid == request.resource.data.userId;
    }
    
    // Alerts: Seulement le propriétaire peut lire
    match /alerts/{document=**} {
      allow read: if request.auth.uid == resource.data.userId;
      allow write: if request.auth.uid == request.resource.data.userId;
    }
  }
}
```

**Résultat :** Un utilisateur ne peut accéder à Firestore que ses propres documents (userId == auth.uid).

### Backend FastAPI - Endpoint `/chatbot/message`

```python
@router.post("/message")
async def message_endpoint(request: Request, ok: bool = Depends(require_firebase_auth)):
    # ...
    user_id = request.state.user.get("uid")  # ✅ Extrait du token Firebase
    
    # ✅ Sauvegarde automatique avec userId
    message_doc = {
        "userId": user_id,  # ✅ Toujours l'utilisateur authentifié
        "sessionId": session_id,
        "content": text,
        "createdAt": firestore.SERVER_TIMESTAMP,
    }
    
    db.collection("chats").document().set(message_doc)
```

**Sécurité :** Le `userId` est **forcé** depuis le token, impossible à modifier.

---

## ❌ Endpoints SQLite Non Sécurisés

Les anciens endpoints qui utilisent SQLite n'ont pas de vérification :

```python
# app/database/models.py

def fetch_answers(session_id: str):
    # ❌ Récupère ANY session_id, sans vérifier userId
    cur.execute("SELECT ... FROM symptom_answers WHERE session_id = ?", (session_id,))
    
def delete_session(session_id: str):
    # ❌ Supprime ANY session_id, sans vérifier userId
    cur.execute("DELETE FROM sessions WHERE session_id = ?", (session_id,))
```

---

## 📋 Table: Sessions en SQLite

```sql
CREATE TABLE sessions (
  session_id TEXT PRIMARY KEY,
  user_id INTEGER,          -- ⚠️ Pas utilisé dans les vérifications
  started_at TEXT,
  ended_at TEXT,
  status TEXT
);
```

**Problème :** Bien que `user_id` existe, il n'est pas utilisé pour valider l'accès.

---

## 🛡️ Solutions de Sécurité

### Solution 1 : Valider session_id avant de l'accéder (Recommandée)

```python
# app/database/models.py - Ajouter fonction de vérification

def get_session_owner(session_id: str) -> str:
    """Retourne le user_id propriétaire de la session."""
    conn = get_connection()
    cur = conn.cursor()
    cur.execute("SELECT user_id FROM sessions WHERE session_id = ?", (session_id,))
    row = cur.fetchone()
    conn.close()
    return row[0] if row else None

# app/routes/chatbot_routes.py - Vérifier la propriété

@router.get("/history/{session_id}")
async def history(session_id: str, ok: bool = Depends(require_firebase_auth)):
    user_id = request.state.user.get("uid")
    
    # ✅ Vérifier que l'utilisateur est propriétaire
    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(status_code=403, detail="Access denied: Session not found or not owned by you")
    
    answers = await run_in_threadpool(fetch_answers, session_id)
    return JSONResponse({"answers": answers})

@router.post("/reset/{session_id}")
async def reset(session_id: str, ok: bool = Depends(require_firebase_auth)):
    user_id = request.state.user.get("uid")
    
    # ✅ Vérifier que l'utilisateur est propriétaire
    owner = await run_in_threadpool(get_session_owner, session_id)
    if owner != user_id:
        raise HTTPException(status_code=403, detail="Access denied: Session not found or not owned by you")
    
    await run_in_threadpool(delete_session, session_id)
    return JSONResponse({"status": "reset"})
```

### Solution 2 : Migrer vers Firestore (Idéale)

Puisque `/chatbot/message` utilise déjà Firestore avec sécurité :

```python
# Au lieu de SQLite, utiliser Firestore pour sessions
# Firestore security rules garantissent l'accès utilisateur

@router.get("/history/{session_id}")
async def history(session_id: str, ok: bool = Depends(require_firebase_auth)):
    user_id = request.state.user.get("uid")
    db = get_firestore_db()
    
    # ✅ Firestore vérifie automatiquement userId
    chats = db.collection("chats")\
        .where("sessionId", "==", session_id)\
        .where("userId", "==", user_id)\
        .stream()
    
    result = [doc.to_dict() for doc in chats]
    if not result:
        raise HTTPException(status_code=404, detail="Session not found")
    
    return JSONResponse({"chats": result})
```

---

## 🔍 Vérification de Sécurité Firestore

### ✅ Firestore Protège les Données

Même si un utilisateur tente d'accéder directement via Firestore SDK :

```dart
// Flutter - Tentative d'accès non autorisé
final db = FirebaseFirestore.instance;

// Essai de lire les données d'un autre utilisateur
final result = db.collection("chats")
    .where("userId", "==", "autre-user-id")  // ❌ Pas l'ID de l'utilisateur courant
    .get();
    
// ❌ REFUSÉ par Firestore security rules
// Error: "Missing or insufficient permissions"
```

Firestore vérifie automatiquement :
```javascript
allow read: if request.auth.uid == resource.data.userId;
```

**Résultat :** `request.auth.uid` (utilisateur authentifié) ≠ `resource.data.userId` (propriétaire) → **REFUSÉ**

---

## 📊 Résumé des Risques

| Component | Données | Accès Contrôlé | Risque |
|-----------|---------|----------------|--------|
| **Firestore** | chats, predictions, alerts | ✅ Security rules | ✅ Sûr |
| **SQLite** | sessions, symptom_answers | ❌ Pas de vérification | 🔴 CRITIQUE |
| **Backend /message** | Crée docs Firestore | ✅ userId forcé | ✅ Sûr |
| **Backend /history** | Lit SQLite | ❌ Pas de vérification | 🔴 CRITIQUE |
| **Backend /reset** | Supprime SQLite | ❌ Pas de vérification | 🔴 CRITIQUE |

---

## 🎬 Recommandations d'Action

### 1️⃣ Court terme (Immédiat)
Implémenter vérification de propriété dans `/history` et `/reset` :
```python
owner = get_session_owner(session_id)
if owner != user_id:
    raise HTTPException(status_code=403, detail="Access denied")
```

### 2️⃣ Moyen terme (Prioritaire)
Migrer endpoints SQLite vers Firestore pour cohérence et sécurité.

### 3️⃣ Long terme (Recommandé)
- Supprimer SQLite (utiliser uniquement Firestore)
- Implémenter audit logging pour toutes les données sensibles
- Tests de pénétration réguliers

---

## 🧪 Test de Vulnérabilité

Pour tester si la vulnérabilité existe :

```bash
# 1. Obtenir une session_id d'un autre utilisateur (ou en générer une)
SESSION_ID="550e8400-e29b-41d4-a716-446655440000"

# 2. S'authentifier comme Utilisateur A
USER_A_TOKEN="<firebase-token-user-a>"

# 3. Essayer d'accéder à la session (inconnue ou appartenant à User B)
curl -X GET http://localhost:8000/chatbot/history/$SESSION_ID \
  -H "Authorization: Bearer $USER_A_TOKEN"

# Résultat actuel (VULNÉRABLE):
# ✅ 200 OK - Retourne les données même si session_id n'appartient pas à User A

# Résultat attendu (SÉCURISÉ):
# ❌ 403 Forbidden - "Access denied: Session not found or not owned by you"
```

---

## ✅ Checklist Sécurité

- [ ] Firestore security rules configurées et testées
- [ ] Endpoints `/history/{session_id}` et `/reset/{session_id}` valident la propriété
- [ ] Tests de pénétration IDOR (Insecure Direct Object Reference)
- [ ] Audit logging des accès aux données sensibles
- [ ] Migration SQLite → Firestore complétée
- [ ] Documentation de sécurité mise à jour

---

**Conclusion :** Les données sauvegardées en **Firestore** (chats, predictions) sont **sûres** grâce aux security rules. Les données en **SQLite** (sessions, answers) sont **vulnérables** car les endpoints ne valident pas la propriété.
