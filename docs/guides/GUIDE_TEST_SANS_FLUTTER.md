# 📱 Guide de Test Sans Installer Flutter

## 🎯 Options Disponibles

Vous avez **3 options principales** pour tester l'application sans installer Flutter :

1. **Option A: Utiliser la Version Web** (Recommandé - Le plus simple)
2. **Option B: Demander un APK Pré-compilé** (Pour Android)
3. **Option C: Utiliser GitHub Actions** (Compilation automatique)

---

## 🌐 Option A: Version Web (Recommandé)

### Avantages
- ✅ Aucune installation nécessaire
- ✅ Fonctionne sur PC et téléphone Android (via navigateur)
- ✅ Test rapide et facile

### Prérequis
- Un navigateur web moderne (Chrome, Firefox, Edge)
- Quelqu'un avec Flutter installé pour compiler une fois (ou utiliser Option C)

### Étapes

#### Étape 1: Compiler la Version Web (Une seule fois)

**Si vous avez accès à un PC avec Flutter installé :**
```bash
cd E:\AI_Cancer_Chatbot\frontend
flutter build web --release
```

**OU utiliser GitHub Actions (voir Option C ci-dessous)**

#### Étape 2: Servir les Fichiers Web

**Option 2A: Utiliser Python (Simple)**
```bash
# Dans le dossier build/web
cd E:\AI_Cancer_Chatbot\frontend\build\web

# Python 3
python -m http.server 8080

# OU Python 2
python -m SimpleHTTPServer 8080
```

**Option 2B: Utiliser Node.js (Si installé)**
```bash
npx http-server build/web -p 8080
```

**Option 2C: Utiliser un serveur web local**
- XAMPP, WAMP, ou tout serveur web local
- Copier le contenu de `build/web` dans le dossier `htdocs` ou `www`

#### Étape 3: Accéder à l'Application

1. **Sur PC:** Ouvrir navigateur → `http://localhost:8080`
2. **Sur Téléphone Android:**
   - Connecter téléphone et PC au même WiFi
   - Trouver l'IP de votre PC (ex: `192.168.1.100`)
   - Ouvrir navigateur sur téléphone → `http://192.168.1.100:8080`

#### Étape 4: Démarrer le Backend

**Important:** Le backend doit être démarré pour que l'app fonctionne.

```bash
cd E:\AI_Cancer_Chatbot\backend
pip install -r requirements.txt
python app/run.py
```

Le backend démarre sur `http://localhost:8000`

**Note:** Si vous testez depuis un téléphone, vous devez :
1. Trouver l'IP de votre PC (ex: `192.168.1.100`)
2. Modifier `chat_screen.dart` pour utiliser cette IP au lieu de `localhost`
3. Ou utiliser un service comme ngrok pour exposer le backend

---

## 📱 Option B: APK Pré-compilé (Pour Android)

### Avantages
- ✅ Installation directe sur téléphone Android
- ✅ Fonctionne comme une vraie app
- ✅ Pas besoin de navigateur

### Prérequis
- Un fichier APK compilé
- Android téléphone avec "Sources inconnues" activé

### Étapes

#### Étape 1: Obtenir un APK

**Option B1: Demander à quelqu'un de compiler**
```bash
# Sur un PC avec Flutter installé
cd E:\AI_Cancer_Chatbot\frontend
flutter build apk --release

# Le fichier sera dans:
# frontend/build/app/outputs/flutter-apk/app-release.apk
```

**Option B2: Utiliser GitHub Actions (voir Option C)**

#### Étape 2: Transférer l'APK sur le Téléphone

1. **Via USB:**
   - Connecter téléphone au PC
   - Copier `app-release.apk` sur le téléphone
   - Ouvrir le fichier sur le téléphone

2. **Via Cloud:**
   - Uploader l'APK sur Google Drive / Dropbox
   - Télécharger depuis le téléphone

3. **Via Email:**
   - Envoyer l'APK par email
   - Ouvrir depuis le téléphone

#### Étape 3: Installer l'APK

1. Sur téléphone Android, aller dans **Paramètres → Sécurité**
2. Activer **"Sources inconnues"** ou **"Installer des apps depuis des sources inconnues"**
3. Ouvrir le fichier APK téléchargé
4. Cliquer sur **"Installer"**

#### Étape 4: Configurer le Backend

**Important:** L'app doit pouvoir accéder au backend.

**Si backend est sur votre PC:**
1. Trouver l'IP de votre PC (ex: `192.168.1.100`)
2. Modifier le code pour utiliser cette IP
3. Recompiler l'APK

**OU utiliser ngrok pour exposer le backend:**
```bash
# Installer ngrok: https://ngrok.com/download
ngrok http 8000

# Vous obtiendrez une URL comme: https://abc123.ngrok.io
# Utiliser cette URL dans l'app au lieu de localhost
```

---

## 🤖 Option C: GitHub Actions (Compilation Automatique)

### Avantages
- ✅ Aucune installation de Flutter nécessaire
- ✅ Compilation automatique à chaque commit
- ✅ APK et Web générés automatiquement

### Étapes

#### Étape 1: Créer le Fichier GitHub Actions

Créer le fichier `.github/workflows/build.yml`:

```yaml
name: Build Flutter App

on:
  push:
    branches: [ main, master ]
  workflow_dispatch:

jobs:
  build-web:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.24.0'
      - run: cd frontend && flutter pub get
      - run: cd frontend && flutter build web --release
      - uses: actions/upload-artifact@v3
        with:
          name: web-build
               path: frontend/build/web

  build-android:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.24.0'
      - run: cd frontend && flutter pub get
      - run: cd frontend && flutter build apk --release
      - uses: actions/upload-artifact@v3
        with:
          name: android-apk
               path: frontend/build/app/outputs/flutter-apk/app-release.apk
```

#### Étape 2: Push sur GitHub

```bash
git add .github/workflows/build.yml
git commit -m "Add GitHub Actions for building"
git push
```

#### Étape 3: Télécharger les Artifacts

1. Aller sur GitHub → Votre repo → **Actions**
2. Cliquer sur le workflow qui vient de s'exécuter
3. Télécharger les artifacts:
   - **web-build** → Pour version web
   - **android-apk** → Pour version Android

#### Étape 4: Utiliser les Fichiers

- **Web:** Extraire et servir avec un serveur HTTP (voir Option A)
- **APK:** Installer sur téléphone (voir Option B)

---

## 🔧 Configuration du Backend pour Tests Distants

### Problème
Si vous testez depuis un téléphone, `localhost:8000` ne fonctionnera pas.

### Solution 1: Utiliser l'IP Locale

1. **Trouver l'IP de votre PC:**
   ```bash
   # Windows
   ipconfig
   # Chercher "IPv4 Address" (ex: 192.168.1.100)
   ```

2. **Modifier le code Flutter:**
   ```dart
   // Dans chat_screen.dart
   static const String _kBackendBaseUrl = 'http://192.168.1.100:8000';
   ```

3. **Recompiler:**
   ```bash
   flutter build web --release
   # OU
   flutter build apk --release
   ```

### Solution 2: Utiliser ngrok (Recommandé)

1. **Installer ngrok:** https://ngrok.com/download

2. **Démarrer le backend:**
   ```bash
   cd E:\AI_Cancer_Chatbot\backend
   python app/run.py
   ```

3. **Exposer avec ngrok:**
   ```bash
   ngrok http 8000
   ```

4. **Copier l'URL HTTPS** (ex: `https://abc123.ngrok.io`)

5. **Modifier le code:**
   ```dart
   static const String _kBackendBaseUrl = 'https://abc123.ngrok.io';
   ```

6. **Recompiler**

**Avantage:** Fonctionne même si PC et téléphone ne sont pas sur le même réseau!

---

## 📋 Checklist Rapide

### Pour Tester sur PC (Web)
- [ ] Compiler version web (une fois)
- [ ] Servir avec serveur HTTP local
- [ ] Démarrer backend sur `localhost:8000`
- [ ] Ouvrir `http://localhost:8080` dans navigateur

### Pour Tester sur Téléphone Android (APK)
- [ ] Obtenir APK (compilation ou GitHub Actions)
- [ ] Activer "Sources inconnues" sur Android
- [ ] Installer APK
- [ ] Configurer backend (IP locale ou ngrok)
- [ ] Tester l'app

### Pour Tester sur Téléphone Android (Web)
- [ ] Compiler version web
- [ ] Servir avec serveur HTTP
- [ ] Trouver IP du PC
- [ ] Accéder depuis navigateur mobile: `http://IP_PC:8080`
- [ ] Configurer backend (IP locale ou ngrok)

---

## 🆘 Dépannage

### Problème: "Cannot connect to backend"
**Solution:**
- Vérifier que backend est démarré
- Vérifier l'URL dans le code (pas `localhost` si test depuis téléphone)
- Vérifier firewall Windows (autoriser port 8000)

### Problème: "CORS error"
**Solution:**
- Vérifier `CORS_ORIGINS` dans backend
- Ajouter l'URL du frontend dans les origines autorisées

### Problème: "Firebase authentication failed"
**Solution:**
- Vérifier configuration Firebase
- Vérifier que `firebase_options.dart` est correct
- Vérifier connexion internet

---

## 💡 Recommandation Finale

**Pour commencer rapidement:**
1. Utiliser **Option A (Web)** - Le plus simple
2. Demander à quelqu'un de compiler une fois
3. Servir avec Python `http.server`
4. Tester sur PC d'abord, puis sur téléphone via WiFi

**Pour distribution:**
1. Utiliser **Option C (GitHub Actions)**
2. Automatiser la compilation
3. Télécharger artifacts automatiquement

---

## 📞 Besoin d'Aide?

Si vous avez besoin que quelqu'un compile l'app pour vous:
1. Partager le code (GitHub)
2. Demander compilation dans un issue
3. Télécharger les artifacts générés

