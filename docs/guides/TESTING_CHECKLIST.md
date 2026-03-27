# 🧪 CHECKLIST DE TEST COMPLET

**Branch:** `integrate-backend-changes`  
**Statut:** Prêt pour test  
**Date:** November 19, 2025

---

## ✅ PHASE 1: PRÉPARATION (5 mins)

- [ ] Ouvrir terminal PowerShell
- [ ] `cd e:\AI_Cancer_Chatbot`
- [ ] `git status` (vérifier branch integrate-backend-changes)
- [ ] `cd frontend` (se placer dans le projet Flutter)
- [ ] `flutter clean` (nettoyer anciens artifacts)
- [ ] `flutter pub get` (réinstaller dépendances)

---

## ✅ PHASE 2: VÉRIFICATION CODE (10 mins)

- [ ] `flutter analyze` (vérifier pas d'erreurs)
  - Doit retourner: "No issues found"
  
- [ ] Vérifier imports Dart
  - [ ] `frontend/lib/screens/home.dart` importe `chat_screen.dart`
  - [ ] `frontend/lib/screens/home.dart` importe `chat_fab.dart`
  - [ ] `frontend/lib/screens/home.dart` importe `chat_welcome_modal.dart`

- [ ] Vérifier files Python
  - [ ] `backend/app/main.py` existe
  - [ ] `backend/app/run.py` existe
  - [ ] `backend/app/routes/chatbot_routes.py` existe
  - [ ] `backend/config/serviceAccountKey.example.json` existe (le vrai fichier credentials ne doit pas être commité)

---

## ✅ PHASE 3: COMPILATION (15 mins)

### Test compilation Android (dry-run)
```bash
flutter build apk --dry-run
```
- [ ] Pas d'erreur
- [ ] "Built successfully"

### Test compilation iOS (dry-run)
```bash
flutter build ios --dry-run
```
- [ ] Pas d'erreur (peut être OK even if "need macOS")

### Test compilation Web
```bash
flutter build web
```
- [ ] Réussi
- [ ] Fichiers générés dans `frontend/build/web/`

---

## ✅ PHASE 4: DÉMARRAGE BACKEND (10 mins)

**Nouveau Terminal 1:**
```bash
cd e:\AI_Cancer_Chatbot\backend
pip install -r requirements.txt
python app/run.py
```

**Vérifications:**
- [ ] Backend démarre sans erreur
- [ ] Message: "Uvicorn running on http://127.0.0.1:8000"
- [ ] Accès à http://localhost:8000/docs
- [ ] Swagger UI chargé correctement
- [ ] Endpoints visibles dans Swagger

---

## ✅ PHASE 5: DÉMARRAGE FRONTEND (10 mins)

**Terminal 2 (nouveau):**
```bash
cd e:\AI_Cancer_Chatbot\frontend
flutter run -d chrome
```

**Vérifications:**
- [ ] App démarre dans Chrome
- [ ] Pas d'erreur de compilation
- [ ] Splash screen visible
- [ ] Interface charge correctement

---

## ✅ PHASE 6: TEST AUTHENTIFICATION (5 mins)

**Dans l'app:**
- [ ] Écran de login visible
- [ ] Bouton "Sign Up" présent
- [ ] Créer un compte de test
  - Email: `test@example.com`
  - Mot de passe: `Test123456!`
- [ ] Login réussi
- [ ] Redirection vers Home Screen

---

## ✅ PHASE 7: TEST HOME SCREEN (5 mins)

**Vérifications visuelles:**
- [ ] Greeting visible: "Good Morning/Afternoon/Evening, [Name]"
- [ ] Last Prediction Card visible
- [ ] Quick Access cards visibles
  - [ ] Cancer Analysis
  - [ ] Emergency
  - [ ] Health Tips
  - [ ] Reports
- [ ] Set Reminder button visible
- [ ] Bottom Navigation Bar visible avec 4 onglets:
  - [ ] Home (sélectionné)
  - [ ] Activity
  - [ ] Chatbot
  - [ ] Profile

---

## ✅ PHASE 8: TEST CHATBOT (20 mins)

### 8.1 - Ouvrir Chatbot
- [ ] Cliquer sur onglet "Chatbot"
- [ ] ChatScreen charge

### 8.2 - Welcome Modal
- [ ] Modal apparaît au premier chargement
- [ ] Texte: "Hi [YourName], I'm your AI Health Assistant"
- [ ] Psychology icon visible
- [ ] "Start Symptom Assessment" button visible
- [ ] Medical disclaimer visible
- [ ] Fermer le modal (clicker dehors ou bouton)

### 8.3 - Message Input
- [ ] Champ input "Ask Ada..." visible
- [ ] Bouton send (avion) visible
- [ ] Clavier apparaît quand on tap dans le champ

### 8.4 - Send Message Test 1
**Taper:** "I have chest pain"
- [ ] Message apparaît à droite (bubble utilisateur)
- [ ] Message dans couleur teal
- [ ] Timestamp visible
- [ ] Loading indicator apparaît
- [ ] Backend respond (voir console Python)

### 8.5 - Receive Response
- [ ] Réponse de l'AI apparaît à gauche (bubble AI)
- [ ] Message dans couleur grise
- [ ] Timestamp visible
- [ ] Auto-scroll vers bas
- [ ] Réponse logique et en rapport avec la question

### 8.6 - Send Message Test 2
**Taper:** "I have a fever"
- [ ] Même processus que 8.4-8.5
- [ ] Vérifier réponse différente

### 8.7 - Send Message Test 3
**Taper:** "hello"
- [ ] Message envoyé
- [ ] Réponse reçue
- [ ] Pas d'erreur crash

### 8.8 - Message History
- [ ] Tous les 3 messages visibles
- [ ] Ordre chronologique correct
- [ ] Pas de messages perdus

### 8.9 - Firestore Persistence
**Vérifier dans Firebase Console:**
- [ ] Collection `chats` existe
- [ ] Doc avec UID utilisateur existe
- [ ] Collection `messages` sous `chats/{uid}/`
- [ ] 6 documents (3 user + 3 AI) visibles
- [ ] Chaque message a: id, content, isUser, timestamp

---

## ✅ PHASE 9: TEST FAB (5 mins)

### 9.1 - FAB Visibility
- [ ] FAB (chat bubble) visible en bas à droite
- [ ] Couleur teal
- [ ] Icon visible

### 9.2 - Unread Badge
- [ ] Badge rouge visible en haut à droite du FAB
- [ ] Nombre de messages non lus affiché
- [ ] Badge disparaît après lecture

### 9.3 - FAB Click
- [ ] Cliquer sur FAB
- [ ] Retour au ChatScreen (ou reste?)
- [ ] Pas d'erreur

---

## ✅ PHASE 10: TEST AUTRES ONGLETS (10 mins)

**Activity Tab:**
- [ ] Clicker sur Activity
- [ ] Page charge
- [ ] Aucune erreur

**Profile Tab:**
- [ ] Clicker sur Profile
- [ ] Affiche profil utilisateur
- [ ] Email visible
- [ ] Nom visible
- [ ] Option logout visible

**Back to Home:**
- [ ] Clicker sur Home
- [ ] Retour à l'accueil
- [ ] État préservé

---

## ✅ PHASE 11: TEST BACKEND ENDPOINTS (5 mins)

**Dans Swagger UI (http://localhost:8000/docs):**

### Test POST /chatbot/message
- [ ] Cliquer sur endpoint
- [ ] Remplir "message": "test symptom"
- [ ] Remplir "text": "test symptom"
- [ ] Remplir "session_id": "uuid-test-123"
- [ ] Cliquer Execute
- [ ] Response 200 OK reçue
- [ ] Response contient: prediction, risk_label, risk_score

### Test GET /history
- [ ] Cliquer sur endpoint
- [ ] Ajouter header: Authorization: Bearer {firebase-id-token}
- [ ] Cliquer Execute
- [ ] Response 200 OK
- [ ] Messages retournés

---

## ✅ PHASE 12: TEST PERFORMANCE (5 mins)

**Dans Chrome DevTools (F12):**

### Network Tab
- [ ] Charger app
- [ ] Vérifier temps de chargement < 3s
- [ ] Vérifier pas de 404 errors
- [ ] Vérifier requêtes backend rapides (< 500ms)

### Console Tab
- [ ] Aucune erreur JavaScript
- [ ] Aucun warning majeur
- [ ] Firestore connections OK

### Memory Tab
- [ ] Mémoire stable
- [ ] Pas de memory leaks
- [ ] Pas de repeated creations

---

## ✅ PHASE 13: TEST EDGE CASES (10 mins)

### Test Empty Message
- [ ] Cliquer send sans texte
- [ ] Message pas envoyé (OK)

### Test Long Message
- [ ] Entrer message de 500+ caractères
- [ ] Envoyer
- [ ] Message dans bubble multi-line
- [ ] Pas d'erreur

### Test Special Characters
- [ ] Envoyer: "!@#$%^&*()"
- [ ] Message envoyé correctement
- [ ] Réponse backend reçue

### Test Offline
- [ ] Stopper backend
- [ ] Essayer envoyer message
- [ ] Fallback message ou erreur gracieuse
- [ ] Pas de crash app

### Test Rapid Messages
- [ ] Envoyer 5 messages rapido
- [ ] Tous reçoivent réponse
- [ ] Pas de perte de messages
- [ ] Ordre chronologique correct

---

## ✅ PHASE 14: TEST FIREBASE INTEGRATION (5 mins)

**In Firebase Console:**
- [ ] Voir user login events
- [ ] Voir Firestore reads/writes
- [ ] Voir Real-time Database updates (si utilisé)
- [ ] Aucune erreur d'authentification
- [ ] Quotas respectés

---

## ✅ PHASE 15: TEST LOGOUT (5 mins)

**Dans Profile Tab:**
- [ ] Cliquer sur Logout
- [ ] Confirmation popup
- [ ] Confirmer logout
- [ ] Retour au Login Screen
- [ ] Session fermée côté Firebase

---

## ✅ PHASE 16: CLEANUP & LOGS (5 mins)

**Backend Console (où tu as lancé `cd backend && python app/run.py`):**
- [ ] Logs montrent les requêtes
- [ ] Pas d'erreur 500
- [ ] Tokens valides
- [ ] Firestore operations logged

**Frontend Console (Chrome DevTools):**
- [ ] Export logs pour documentation
- [ ] Screenshots pour PR

---

## 📊 RÉSUMÉ DE TEST

**Total temps estimé:** 2-3 heures

**Domaines couverts:**
- ✅ Compilation & déploiement
- ✅ Authentication & authorization
- ✅ Chatbot end-to-end
- ✅ Firestore persistence
- ✅ Backend communication
- ✅ UI/UX responsiveness
- ✅ Performance
- ✅ Edge cases
- ✅ Firebase integration
- ✅ Error handling

**Résultats acceptables:**
- ✅ Toutes les phases sans erreur majeure
- ✅ Chatbot fonctionne end-to-end
- ✅ Pas de data loss
- ✅ Performance acceptable (< 1s par requête)
- ✅ Pas de crash

---

## 🎯 PROCHAINES ÉTAPES

**Si tous les tests passent:**
1. ✅ Commit final si besoin
2. ✅ Push to GitHub
3. ✅ Merge to main
4. ✅ Notifier collaborateur

**Si problèmes trouvés:**
1. 🔧 Fixer sur cette branche
2. 🧪 Re-tester
3. 💾 Commit fix
4. 📤 Re-push

---

**Bonne chance avec les tests! 🚀**
