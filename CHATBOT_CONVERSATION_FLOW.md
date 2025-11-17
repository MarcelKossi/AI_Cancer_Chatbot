# Flux de Conversation Utilisateur-Chatbot

## 🎯 Vue d'ensemble

Quand un utilisateur tape un message dans le chat, voici ce qui se passe en détail.

---

## 📱 FRONTEND (Flutter) - Ce que l'utilisateur voit

### 1. **Utilisateur tape un message et appuie sur "Envoyer"**

```
ChatScreen (_handleSend method)
    ↓
    Capture du message texte
    └─→ "I have chest pain and persistent cough"
```

### 2. **Créer un message utilisateur et l'afficher immédiatement**

```dart
// File: lib/chatbot/screens/chat_screen.dart line 59-73

Future<void> _handleSend(String text) async {
    final uid = _auth.currentUser?.uid ?? 'anonymous';
    
    // Créer message utilisateur
    final userMsg = MessageModel(
      id: DateTime.now().toIso8601String(),
      content: text,
      isUser: true,  // ✅ Marqué comme message utilisateur
      timestamp: DateTime.now(),
    );
    
    // Sauvegarder dans Firestore et afficher immédiatement
    await _chatService.sendMessage(userMsg);  // Affiche le message dans l'UI
    
    // Appeler le backend pour obtenir la réponse
    final reply = await _aiService.getResponse(text);
```

### 3. **Appel HTTP au backend**

```dart
// File: lib/chatbot/services/ai_service.dart line 25-50

Future<String> getResponse(String userMessage) async {
    // 1️⃣ Récupérer le Firebase ID token
    String? idToken;
    final user = _auth.currentUser;
    if (user != null) {
        idToken = await user.getIdToken();  // Token d'authentification Firebase
    }

    // 2️⃣ Préparer la requête HTTP
    final uri = Uri.parse('$baseUrl/chatbot/message');
    final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',  // ✅ Token Firebase
    };

    // 3️⃣ Envoyer le message au backend
    final body = jsonEncode({
        'message': userMessage,
        'text': userMessage,
        'session_id': _sessionId,  // Session UUID persistente
        'type': 'text',
    });
    
    final resp = await http.post(uri, headers: headers, body: body)
        .timeout(const Duration(seconds: 15));
```

### 4. **Traiter la réponse du backend et afficher la réponse AI**

```dart
// File: lib/chatbot/services/ai_service.dart line 52-75

if (resp.statusCode == 200) {
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    
    // Extraire les données pertinentes
    final prediction = data['prediction'] as Map<String, dynamic>?;
    final scoring = data['scoring'] as Map<String, dynamic>?;
    final matched = scoring?['matched'] as List?;
    
    // Formater une réponse lisible
    String reply = 'Analysis complete. ';
    if (matched != null && matched.isNotEmpty) {
        reply += 'Symptoms detected: ${matched.join(", ")}. ';
    }
    if (riskLabel != null) {
        reply += 'Risk level: $riskLabel (score: ${riskScore.toStringAsFixed(2)}). '
                + 'Please consult a healthcare professional for accurate diagnosis.';
    }
    
    // Créer message AI et afficher
    final aiMsg = MessageModel(
        id: DateTime.now().toIso8601String() + '-ai',
        content: reply,
        isUser: false,  // ✅ Marqué comme message AI
        timestamp: DateTime.now(),
    );
    await _chatService.sendMessage(aiMsg);  // Affiche la réponse dans l'UI
}
```

**Résultat à l'écran :**
```
┌─────────────────────────────────────┐
│ 👤 You: I have chest pain...        │
│ 🤖 AI: Analysis complete.            │
│    Symptoms detected: chest_pain...  │
│    Risk level: High (0.78)          │
│    Please consult a healthcare...    │
└─────────────────────────────────────┘
```

---

## 🔧 BACKEND (FastAPI) - Ce qui se passe côté serveur

### Request HTTP reçue du frontend

```json
POST /chatbot/message HTTP/1.1
Host: localhost:8000
Content-Type: application/json
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...

{
  "message": "I have chest pain and persistent cough",
  "text": "I have chest pain and persistent cough",
  "session_id": "550e8400-e29b-41d4-a716-446655440000",
  "type": "text"
}
```

### **ÉTAPE 1 : Vérification Firebase Auth**

```python
# File: app/routes/chatbot_routes.py line 16-42
# Dépendance: require_firebase_auth

def require_firebase_auth(request: Request):
    # 1. Extraire le token du header Authorization
    auth_header = request.headers.get("authorization")
    token = auth_header.split(None, 1)[1]  # "eyJhbGciOi..."
    
    # 2. Vérifier le token avec Firebase Admin SDK
    from firebase_admin import auth as firebase_auth
    decoded = firebase_auth.verify_id_token(token)
    
    # 3. Attacher les infos utilisateur à la requête
    request.state.user = {
        "uid": "firebase-user-12345",  # ID utilisateur Firebase
        "email": "user@example.com",
        "claims": decoded
    }
    return True
```

**Si token invalide → Erreur 401 Unauthorized**

---

### **ÉTAPE 2 : Valider et Nettoyer le Message**

```python
# File: app/routes/chatbot_routes.py line 135-145

payload = await request.json()
text = sanitize_text(payload.get("message") or "")

# Résultat: "i have chest pain and persistent cough"
# (texte nettoyé des caractères dangereux)

user_id = request.state.user.get("uid")  # "firebase-user-12345"
session_id = payload.get("session_id") or str(uuid.uuid4())
```

---

### **ÉTAPE 3 : Sauvegarder le Message en Firestore**

```python
# File: app/routes/chatbot_routes.py line 157-175

initialize_firebase()
db = get_firestore_db()

# Préparer le document
message_doc = {
    "userId": "firebase-user-12345",
    "sessionId": "550e8400-e29b-41d4-a716-446655440000",
    "content": "i have chest pain and persistent cough",
    "type": "text",
    "raw": {},
    "createdAt": firestore.SERVER_TIMESTAMP,
}

# Écrire en Firestore (collection: chats)
chat_id = db.collection("chats").document().set(message_doc)
```

**Firestore Collection 'chats' :**
```
chats/
├── doc_abc123def456
│   ├── userId: "firebase-user-12345"
│   ├── sessionId: "550e8400-e29b-41d4-a716-446655440000"
│   ├── content: "i have chest pain and persistent cough"
│   ├── type: "text"
│   └── createdAt: 2025-11-17T14:30:25.123Z
└── ...
```

---

### **ÉTAPE 4 : Extraction de Symptômes**

```python
# File: app/routes/chatbot_routes.py line 188
# Utilise: app/chatbot/logic.py

from app.chatbot.logic import score_symptoms_from_text

scoring = score_symptoms_from_text(text)
```

**Détail du traitement (logic.py) :**

```python
# File: app/chatbot/logic.py

def score_symptoms_from_text(text: str) -> Dict[str, Any]:
    # 1. Charger les données symptômes
    data = load_symptoms_data()  # Charge symptoms_data.yaml
    
    # 2. Extraire les symptômes du texte
    matched = extract_symptoms_from_text(text)
    # Applique une correspondance regex mot-par-mot
    # Pattern: r"\b" + re.escape(synonym) + r"\b"
    # Résultat: ["chest_pain", "cough"]
    
    # 3. Scorer les symptômes
    scores = {}
    for sid in matched:
        sdef = data.get("symptoms", {}).get(sid, {})
        scores[sid] = float(sdef.get("weight", 0.0))
    # Résultat: {"chest_pain": 0.8, "cough": 0.6}
    
    return {
        "scores": {"chest_pain": 0.8, "cough": 0.6},
        "matched": ["chest_pain", "cough"]
    }
```

**Fichier de configuration :** `app/chatbot/symptoms_data.yaml`

```yaml
symptoms:
  chest_pain:
    name: "Chest pain"
    synonyms: ["chest pain", "thoracic pain", "pain in chest"]
    weight: 0.8
    urgency: true  # ⚠️ Symptôme urgent
    
  cough:
    name: "Persistent cough"
    synonyms: ["cough", "chronic cough", "persistent cough"]
    weight: 0.6

cancers:
  lung_cancer:
    symptoms: ["chest_pain", "cough"]
    description: "Lung cancer risk factors"
```

**Résultat du scoring :**
```json
{
  "scores": {"chest_pain": 0.8, "cough": 0.6},
  "matched": ["chest_pain", "cough"]
}
```

---

### **ÉTAPE 5 : Prédiction de Risque (ML ou Stub)**

```python
# File: app/routes/chatbot_routes.py line 191-196

features = list(scoring.get("scores", {}).values())  # [0.8, 0.6]

try:
    if load_model():  # Essaie de charger un modèle ML
        proba = model_predict(features)  # Prédiction ML
        pred_result = {
            "risk_score": proba,
            "risk_label": "High" if proba >= 0.7 else "Medium" if proba >= 0.4 else "Low"
        }
    else:
        pred_result = predict_from_features(features)  # Fallback
except:
    pred_result = predict_from_features(features)  # Stub inference
```

**Stub Inference (Fallback) :**

```python
# File: app/chatbot/inference_stub.py

def predict_from_features(features: List[float]):
    score = sum(features) / (len(features) + 1.0)
    proba = min(0.99, max(0.01, (score / 10.0) + random.uniform(-0.05, 0.05)))
    
    # Avec features=[0.8, 0.6] → score ≈ 0.56 → proba ≈ 0.78
    label = "High" if proba >= 0.7 else "Medium" if proba >= 0.4 else "Low"
    
    return {
        "risk_score": 0.78,
        "risk_label": "High",
        "explanation": {"f0": 0.08, "f1": 0.06}
    }
```

---

### **ÉTAPE 6 : Sauvegarder la Prédiction en Firestore**

```python
# File: app/routes/chatbot_routes.py line 198-210

pred_doc = {
    "userId": "firebase-user-12345",
    "sessionId": "550e8400-e29b-41d4-a716-446655440000",
    "chatId": "abc123def456",  # Référence au message
    "symptoms": ["chest_pain", "cough"],
    "scores": {"chest_pain": 0.8, "cough": 0.6},
    "prediction": {
        "risk_score": 0.78,
        "risk_label": "High"
    },
    "createdAt": firestore.SERVER_TIMESTAMP,
}

pred_id = db.collection("predictions").document().set(pred_doc)
```

**Firestore Collection 'predictions' :**
```
predictions/
├── doc_xyz789
│   ├── userId: "firebase-user-12345"
│   ├── sessionId: "550e8400-e29b-41d4-a716-446655440000"
│   ├── chatId: "abc123def456"
│   ├── symptoms: ["chest_pain", "cough"]
│   ├── scores: {"chest_pain": 0.8, "cough": 0.6}
│   ├── prediction: {"risk_score": 0.78, "risk_label": "High"}
│   └── createdAt: 2025-11-17T14:30:25.456Z
└── ...
```

---

### **ÉTAPE 7 : Vérifier les Règles (Emergency Detection)**

```python
# File: app/routes/chatbot_routes.py line 226-232

action = analyze_message_with_rules([
    {"question_id": "free_text", "answer": text}
])

# Charge app/utiles/rules.yaml et évalue les règles
```

**Fichier de règles :** `app/utiles/rules.yaml`

```yaml
rules:
  - id: emergency_chest_pain
    action: EMERGENCY_ALERT
    conditions:
      - question_id: free_text
        field: null  # Match toute la réponse
        equals: "chest pain"  # Recherche exacte
        
  - id: massive_bleeding
    action: EMERGENCY_911
    conditions:
      - question_id: free_text
        field: null
        equals: "massive bleeding"
```

**Résultat :** Si les conditions correspondent → `action = "EMERGENCY_ALERT"`

---

### **ÉTAPE 8 : Créer une Alerte si nécessaire**

```python
# File: app/routes/chatbot_routes.py line 231-237

if action and "emerg" in action.lower():
    create_alert(
        user_id="firebase-user-12345",
        session_id="550e8400-e29b-41d4-a716-446655440000",
        alert_level="EMERGENCY",
        message="Rule from /message: EMERGENCY_ALERT"
    )
```

**Firestore Collection 'alerts' :**
```
alerts/
├── doc_alert001
│   ├── userId: "firebase-user-12345"
│   ├── sessionId: "550e8400-e29b-41d4-a716-446655440000"
│   ├── alert_level: "EMERGENCY"
│   ├── message: "Rule from /message: EMERGENCY_ALERT"
│   ├── notified: 0 (ou 1 si déjà notifié)
│   └── createdAt: 2025-11-17T14:30:25.789Z
└── ...
```

---

### **ÉTAPE 9 : Retourner la Réponse au Frontend**

```python
# File: app/routes/chatbot_routes.py line 211-225

response = {
    "chat_id": "abc123def456",
    "session_id": "550e8400-e29b-41d4-a716-446655440000",
    "prediction_id": "xyz789",
    "scoring": {
        "scores": {"chest_pain": 0.8, "cough": 0.6},
        "matched": ["chest_pain", "cough"]
    },
    "prediction": {
        "risk_score": 0.78,
        "risk_label": "High"
    },
    "next": "continue",
    "action": "emergency_alert"  # Seulement si règle déclenchée
}

return JSONResponse(response)
```

**HTTP Response 200 OK :**
```json
{
  "chat_id": "abc123def456",
  "session_id": "550e8400-e29b-41d4-a716-446655440000",
  "prediction_id": "xyz789",
  "scoring": {
    "scores": {"chest_pain": 0.8, "cough": 0.6},
    "matched": ["chest_pain", "cough"]
  },
  "prediction": {
    "risk_score": 0.78,
    "risk_label": "High"
  },
  "next": "continue",
  "action": "emergency_alert"
}
```

---

## 🔄 Diagramme Complet du Flux

```
┌─────────────────────────────────────────────────────────────────────┐
│                          FRONTEND (Flutter)                          │
├─────────────────────────────────────────────────────────────────────┤
│                                                                      │
│  1️⃣ User types "I have chest pain"                                  │
│      ↓                                                               │
│  2️⃣ _handleSend() creates userMsg and saves to Firestore            │
│      ↓                                                               │
│  3️⃣ AiService.getResponse() prepares HTTP request                   │
│      ├─ Get Firebase ID token                                       │
│      ├─ Headers: Authorization: Bearer <token>                      │
│      └─ Body: {message, session_id, type}                           │
│      ↓                                                               │
│  4️⃣ POST /chatbot/message                                            │
│                                                                      │
└─────────────────────────────────────────────────────────────────────┘
                              ↓
        ┌─────────────────────────────────────────────────────────────┐
        │                   BACKEND (FastAPI)                         │
        ├─────────────────────────────────────────────────────────────┤
        │                                                             │
        │  1️⃣ require_firebase_auth dependency                        │
        │      ├─ Extract token from Authorization header            │
        │      ├─ Verify with Firebase Admin SDK                    │
        │      └─ Extract user_id from token claims                 │
        │      ↓                                                     │
        │  2️⃣ Sanitize text                                          │
        │      ↓                                                     │
        │  3️⃣ Save message to Firestore (chats collection)           │
        │      ↓                                                     │
        │  4️⃣ Extract symptoms (app/chatbot/logic.py)                │
        │      ├─ Load symptoms_data.yaml                           │
        │      ├─ Regex match symptoms in text                      │
        │      └─ Result: ["chest_pain", "cough"]                   │
        │      ↓                                                     │
        │  5️⃣ Score symptoms                                         │
        │      └─ Result: {"chest_pain": 0.8, "cough": 0.6}         │
        │      ↓                                                     │
        │  6️⃣ ML Prediction or Stub inference                        │
        │      ├─ Try load_model()                                  │
        │      ├─ If fails → predict_from_features()                │
        │      └─ Result: {risk_score: 0.78, risk_label: "High"}    │
        │      ↓                                                     │
        │  7️⃣ Save prediction to Firestore (predictions collection)  │
        │      ↓                                                     │
        │  8️⃣ Check rules (rules_engine.py)                          │
        │      ├─ Load rules.yaml                                   │
        │      ├─ Match conditions                                  │
        │      └─ If matched → action = "EMERGENCY_ALERT"           │
        │      ↓                                                     │
        │  9️⃣ Create alert if needed                                │
        │      ↓                                                     │
        │  🔟 Return JSON response with:                            │
        │      ├─ chat_id, prediction_id                            │
        │      ├─ scoring, prediction results                       │
        │      ├─ action (if rule triggered)                        │
        │      └─ next: "continue"                                  │
        │                                                             │
        └─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────────┐
│                          FRONTEND (Flutter)                          │
├─────────────────────────────────────────────────────────────────────┤
│                                                                      │
│  5️⃣ Receive JSON response                                            │
│      ↓                                                               │
│  6️⃣ Format user-friendly message:                                    │
│      "Analysis complete.                                            │
│       Symptoms detected: chest_pain, cough.                         │
│       Risk level: High (0.78).                                      │
│       Please consult a healthcare professional..."                 │
│      ↓                                                               │
│  7️⃣ Create aiMsg and save to Firestore                              │
│      ↓                                                               │
│  8️⃣ Display in chat UI                                              │
│      ↓                                                               │
│  ✅ User sees response and can continue chatting                     │
│                                                                      │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 📊 Données Persistes en Firestore

Après une conversation complète :

```
Firestore Database
│
├── chats/
│   └── doc_abc123 {
│       "userId": "firebase-user-12345",
│       "sessionId": "session-uuid",
│       "content": "i have chest pain and persistent cough",
│       "type": "text",
│       "createdAt": 2025-11-17T14:30:25.123Z
│   }
│
├── predictions/
│   └── doc_xyz789 {
│       "userId": "firebase-user-12345",
│       "sessionId": "session-uuid",
│       "chatId": "doc_abc123",
│       "symptoms": ["chest_pain", "cough"],
│       "scores": {"chest_pain": 0.8, "cough": 0.6},
│       "prediction": {"risk_score": 0.78, "risk_label": "High"},
│       "createdAt": 2025-11-17T14:30:25.456Z
│   }
│
└── alerts/ (si règle déclenchée)
    └── doc_alert001 {
        "userId": "firebase-user-12345",
        "sessionId": "session-uuid",
        "alert_level": "EMERGENCY",
        "message": "Rule from /message: EMERGENCY_ALERT",
        "notified": 0,
        "createdAt": 2025-11-17T14:30:25.789Z
    }
```

---

## 🚀 Optimisations et Sécurité

| Aspect | Implémentation |
|--------|-----------------|
| **Authentification** | Firebase ID token vérifié sur chaque requête |
| **Async Operations** | `run_in_threadpool` pour éviter le blocage |
| **Model Loading** | Modèle ML chargé une fois en mémoire |
| **User Data Isolation** | Firestore security rules : `userId == request.auth.uid` |
| **Error Handling** | Fallback responses si backend/ML indisponible |
| **Session Persistence** | UUID persistant par session pour tracking |
| **CORS** | Configuré pour production domain only |

---

## 🔍 Debugging Tips

Pour tracer une requête complète :

```bash
# 1. Frontend logs
Flutter: GET token → send request → receive response → display

# 2. Backend logs
Backend: Receive request → Verify auth → Process → Save to Firestore → Return response

# 3. Firestore monitoring
Open Firebase Console → Firestore → View chats/predictions collections

# 4. Test avec curl
curl -X POST http://localhost:8000/chatbot/message \
  -H "Authorization: Bearer <firebase-id-token>" \
  -H "Content-Type: application/json" \
  -d '{"message":"test","session_id":"test-123"}'
```

---

C'est le flux complet ! Chaque message traverse ce pipeline : authentification → traitement → scoring → prédiction → sauvegarde → réponse.
