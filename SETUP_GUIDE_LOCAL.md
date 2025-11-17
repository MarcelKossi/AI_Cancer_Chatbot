# 🚀 Guide Complet - Lancer l'Application en Local

## 📋 Table des Matières
1. [Requirements](#requirements)
2. [Installation Backend](#installation-backend)
3. [Installation Frontend](#installation-frontend)
4. [Configuration](#configuration)
5. [Lancer l'Application](#lancer-lapplication)
6. [Troubleshooting](#troubleshooting)

---

## ⚙️ Requirements

### **Machine Requirements**

| Composant | Version Minimale | Recommandée |
|-----------|-----------------|------------|
| Python | 3.8+ | 3.10+ |
| Node.js | 14+ | 18+ |
| Flutter | 3.0+ | 3.16+ |
| Java JDK | 11+ | 17+ |
| Android SDK | API 21+ | API 31+ |
| Git | 2.25+ | Latest |

### **Espace Disque**
- Backend Python + dépendances : ~500MB
- Flutter SDK + dépendances : ~3GB
- Android SDK + emulator : ~2-5GB
- **Total recommandé : ~10GB libre**

### **RAM Recommandée**
- Minimum : 8GB
- Recommandé : 16GB (surtout si émulateur Android)

---

## 🔧 Installation Backend (FastAPI)

### **Étape 1 : Cloner le repository**

```bash
git clone https://github.com/MarcelKossi/AI_Cancer_Chatbot.git
cd AI_Cancer_Chatbot
```

### **Étape 2 : Créer virtual environment Python**

**Windows (PowerShell) :**
```powershell
python -m venv venv
.\venv\Scripts\Activate.ps1
```

**macOS/Linux :**
```bash
python3 -m venv venv
source venv/bin/activate
```

### **Étape 3 : Installer les dépendances**

```bash
pip install --upgrade pip
pip install -r requirements.txt
```

**Vérifier l'installation :**
```bash
pip list
```

Doit afficher :
- ✅ fastapi
- ✅ uvicorn
- ✅ firebase-admin
- ✅ python-dotenv
- ✅ pyyaml

### **Étape 4 : Configuration Firebase**

#### **Option A : Firestore Emulator (Local Development - RECOMMANDÉ)**

```bash
# Installer Firebase CLI
npm install -g firebase-tools

# Vérifier l'installation
firebase --version
```

**Configurer Firestore Emulator :**
```bash
# Dans le dossier du projet
firebase init emulator

# Sélectionner:
# ✅ Firestore Emulator
# ✅ Firebase Auth Emulator (optionnel)
# Port par défaut: 8080 (Firestore), 9099 (Auth)
```

**Démarrer l'émulateur :**
```bash
firebase emulators:start
```

Output attendu :
```
✔  Emulator started at http://localhost:4000
i  firestore: Listening on 127.0.0.1:8080
```

#### **Option B : Firebase Cloud (Production)**

Si tu utilises Firebase Cloud au lieu de l'émulateur :

```bash
# Télécharger le service account JSON depuis:
# Firebase Console → Project Settings → Service Accounts → Generate private key

# Placer le fichier:
# app/config/serviceAccountKey.json
```

### **Étape 5 : Variables d'Environnement**

Créer fichier `.env` à la racine :

```bash
# Backend Configuration
BACKEND_PORT=8000
BACKEND_HOST=0.0.0.0

# Firebase (Emulator)
FIREBASE_EMULATOR_HOST=localhost:8080
FIRESTORE_EMULATOR_HOST=localhost:8080

# Ou si Production Firebase:
# GOOGLE_APPLICATION_CREDENTIALS=app/config/serviceAccountKey.json

# Base de données
DATABASE_URL=sqlite:///app/database/chatbot.db

# API Keys
SECRET_KEY=your-secret-key-here-change-in-production
API_KEY=your-api-key-here

# Feature Flags
USE_EMULATOR=true
```

### **Étape 6 : Initialiser la Base de Données**

```bash
python app/database/db.py
```

Cela crée les tables SQLite si elles n'existent pas.

### **Étape 7 : Lancer le Backend**

```bash
python app/run.py
```

Ou avec uvicorn directement :
```bash
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

**Output attendu :**
```
INFO:     Uvicorn running on http://0.0.0.0:8000
INFO:     Application startup complete
```

**Tester le backend :**
```bash
curl http://localhost:8000/docs
# Doit ouvrir Swagger UI
```

---

## 📱 Installation Frontend (Flutter)

### **Étape 1 : Installer Flutter**

**Windows :**
1. Télécharger : https://flutter.dev/docs/get-started/install/windows
2. Extraire dans `C:\flutter` (ou chemin sans espaces)
3. Ajouter `C:\flutter\bin` au PATH (System Environment Variables)

**macOS :**
```bash
brew install flutter
```

**Linux :**
```bash
git clone https://github.com/flutter/flutter.git -b stable
export PATH="$PATH:`pwd`/flutter/bin"
```

**Vérifier :**
```bash
flutter --version
flutter doctor
```

### **Étape 2 : Installer les dépendances Flutter**

```bash
cd app/frontend/aicancer
flutter pub get
```

### **Étape 3 : Configurer Android**

**Installer Android SDK :**
```bash
flutter doctor --android-licenses
# Accepter toutes les licences (appuyer sur 'y')
```

**Configurer local.properties :**

Éditer `app/frontend/aicancer/android/local.properties` :

```properties
# Windows
sdk.dir=C:\\Users\\YourUsername\\AppData\\Local\\Android\\sdk
flutter.sdk=C:\\Path\\To\\flutter

# macOS/Linux
# sdk.dir=/Users/username/Library/Android/sdk
# flutter.sdk=/path/to/flutter

flutter.buildMode=debug
flutter.versionName=1.0.0
flutter.versionCode=1
```

**Trouver les chemins :**
```bash
flutter doctor -v
# Affiche: Android SDK at /path/to/sdk
```

### **Étape 4 : Configurer Firebase Frontend**

```bash
# Depuis le dossier frontend
flutterfire configure
```

Cela génère `firebase_options.dart` automatiquement.

**Manuellement (si flutterfire configure ne fonctionne pas) :**

Éditer `lib/firebase_options.dart` avec tes credentials Firebase.

### **Étape 5 : Configurer le Backend URL**

Éditer `lib/chatbot/screens/chat_screen.dart` ligne 20 :

```dart
// Pour développement local:
static const String _kBackendBaseUrl = 'http://localhost:8000';

// Ou avec l'IP réelle de ta machine si téléphone sur réseau différent:
// static const String _kBackendBaseUrl = 'http://192.168.1.XXX:8000';
```

### **Étape 6 : Vérifier la Configuration**

```bash
flutter doctor

# Output attendu (Windows):
✅ Flutter (Channel stable, 3.x.x)
✅ Android toolchain
✅ Visual Studio Code
✅ Connected device (emulator ou téléphone)
```

---

## 🚀 Lancer l'Application

### **Configuration 1 : Sur Émulateur Android (Recommandé pour dev)**

#### **Démarrer l'émulateur :**
```bash
# Lister les émulateurs disponibles
flutter emulators

# Démarrer un émulateur
flutter emulators launch Pixel_4_API_30
# Ou depuis Android Studio: Tools → Device Manager → Play
```

#### **Lancer l'app sur émulateur :**
```bash
cd app/frontend/aicancer
flutter run
```

#### **Résoudre les problèmes :**
```bash
# Nettoyer le build
flutter clean
flutter pub get

# Reconstruire
flutter run --verbose
```

### **Configuration 2 : Sur Téléphone Réel**

#### **Prérequis :**
- ✅ USB Debugging activé (Developer Settings → USB Debugging)
- ✅ Câble USB connecté
- ✅ Drivers USB installés (pour Windows)

#### **Connecter le téléphone :**
```bash
# Vérifier que le téléphone est détecté
flutter devices

# Output:
# emulator-5554 • Android SDK built for x86 • Android 11 • emulator
# R38M80ABCDE   • Samsung Galaxy S21      • Android 12 • android-arm64
```

#### **Lancer l'app :**
```bash
flutter run

# Ou spécifier l'appareil:
flutter run -d R38M80ABCDE
```

### **Configuration 3 : Mode Release (Testing)**

```bash
# Pour simuler production
flutter run --release
```

---

## 📊 Architecture Complète (Local Development)

```
┌─────────────────────────────────────────────────────────────┐
│ Développeur PC                                              │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Backend (FastAPI)                 Frontend (Flutter)        │
│  ┌──────────────────┐              ┌───────────────────┐   │
│  │ localhost:8000   │◄────HTTP────►│ Émulateur Android │   │
│  │                  │              │ ou Téléphone      │   │
│  │ POST /chatbot    │              │                   │   │
│  │ GET /user/health │              │ hot reload ✨     │   │
│  │ etc.             │              │                   │   │
│  └──────────────────┘              └───────────────────┘   │
│         ▲                                                    │
│         │ (SQLite)                                           │
│  ┌──────────────────┐                                       │
│  │ Firestore        │                                       │
│  │ Emulator         │                                       │
│  │ localhost:8080   │                                       │
│  └──────────────────┘                                       │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

---

## ✅ Checklist de Lancement

### **Backend (Terminal 1)**
- [ ] Python venv activé
- [ ] `pip install -r requirements.txt` complété
- [ ] Firebase Emulator lancé (si utilisant emulator)
- [ ] `.env` configuré
- [ ] Backend lancé : `python app/run.py`
- [ ] Swagger accessible : `http://localhost:8000/docs`

### **Frontend (Terminal 2)**
- [ ] Flutter SDK installé
- [ ] `flutter doctor` = tous ✅
- [ ] Android SDK/Emulator configuré
- [ ] `flutter pub get` dans le dossier frontend
- [ ] Backend URL configuré dans `chat_screen.dart`
- [ ] `flutter run` lancé

### **Vérifications Finales**
- [ ] Émulateur/Téléphone connecté
- [ ] App se lance sans erreur
- [ ] HomeScreen visible
- [ ] Bouton "Chatbot" cliquable
- [ ] Welcome Modal s'ouvre
- [ ] "Start Assessment" redirige vers ChatScreen
- [ ] Messages s'envoient et reçoivent du backend

---

## 🐛 Troubleshooting Courant

### **Backend ne démarre pas**
```bash
# Erreur: "Port 8000 already in use"
# Solution: Fermer le processus
lsof -i :8000  # macOS/Linux
netstat -ano | findstr :8000  # Windows
kill -9 <PID>  # macOS/Linux
```

### **Firestore Emulator connexion refuse**
```bash
# Erreur: "Failed to connect to emulator"
# Vérifier que l'émulateur est lancé:
firebase emulators:start

# Vérifier la variable d'env:
echo $FIRESTORE_EMULATOR_HOST  # macOS/Linux
echo %FIRESTORE_EMULATOR_HOST%  # Windows
```

### **Flutter ne trouve pas Android SDK**
```bash
# Lancer:
flutter doctor -v

# Puis éditer local.properties avec le bon chemin
# Redémarrer: flutter clean && flutter pub get
```

### **App ne communique pas avec backend**
```dart
// Vérifier que l'IP est correcte dans chat_screen.dart
// Depuis l'app:
Settings → Developer → Network Info
Doit afficher: http://[IP_PC]:8000

// Depuis le PC, tester:
curl http://192.168.X.X:8000/docs
```

### **Messages n'arrivent pas au backend**
```bash
# Vérifier les logs du backend:
# Terminal backend doit afficher les POST requests

# Vérifier Firebase:
firebase emulators:start --debug
# Doit afficher les écritures Firestore
```

---

## 📱 Recommandations d'Utilisation

### **Pour Développement Rapide**
```bash
# Terminal 1: Backend avec hot-reload
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# Terminal 2: Frontend avec hot-reload
flutter run -v

# Terminal 3: Firebase Emulator
firebase emulators:start
```

### **Pour Testing Production-like**
```bash
# Backend en mode release
python app/run.py  # (sans --reload)

# Frontend en mode release
flutter run --release
```

---

## 🎯 Configuration Recommandée par Scénario

### **Scénario 1 : Développement Local (1 PC)**
```
Backend: http://localhost:8000
Émulateur Android: Connexion interne
Firebase: Emulator (localhost:8080)
✅ Plus rapide, pas de dépendances réseau externes
```

### **Scénario 2 : Testing Multi-Devices (Même réseau)**
```
PC Dev: 192.168.1.100:8000
Téléphone A: Connecté via USB (localhost:8000)
Téléphone B: Connecté via WiFi (192.168.1.100:8000)
Firebase: Emulator sur PC
✅ Teste le réseau WiFi aussi
```

### **Scénario 3 : Production Cloud**
```
Backend: https://api.example.com
Frontend: Pointe vers production API
Firebase: Production Cloud Firestore
❌ Ne pas utiliser en dev (coûteux)
```

---

## 📚 Ressources Utiles

- Flutter Installation: https://flutter.dev/docs/get-started/install
- FastAPI Documentation: https://fastapi.tiangolo.com/
- Firebase Emulator: https://firebase.google.com/docs/emulator-suite
- Android Studio: https://developer.android.com/studio

---

## ✅ Résumé des Étapes Essentielles

```bash
# 1. Backend
git clone https://github.com/MarcelKossi/AI_Cancer_Chatbot.git
cd AI_Cancer_Chatbot
python -m venv venv
.\venv\Scripts\Activate.ps1  # Windows
pip install -r requirements.txt
firebase emulators:start  # Terminal A

# 2. Backend lancé (Terminal B)
python app/run.py

# 3. Frontend
cd app/frontend/aicancer
flutter pub get
flutter run  # Terminal C

# 4. Accéder à l'app
# Émulateur/Téléphone affiche l'app Flutter
# Cliquer sur "Chatbot" → Welcome Modal
# "Start Assessment" → Chat fonctionne
```

**L'application est prête ! 🎉**
