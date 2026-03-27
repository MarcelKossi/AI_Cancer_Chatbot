# 🚀 Démarrage Rapide - Sans Flutter

## Option la Plus Simple: Version Web

### Étape 1: Obtenir les Fichiers Web

**Option A: Demander à quelqu'un de compiler**
```bash
# Sur un PC avec Flutter installé
cd frontend
flutter build web --release
```

**Option B: Utiliser GitHub Actions (Automatique)**
1. Push votre code sur GitHub
2. Aller dans **Actions** → Le workflow s'exécute automatiquement
3. Télécharger l'artifact **web-build**

### Étape 2: Servir les Fichiers

**Windows:**
```bash
# Double-cliquer sur frontend/serve_web.bat
# OU
cd frontend\build\web
python -m http.server 8080
```

**Linux/Mac:**
```bash
# Rendre exécutable
chmod +x frontend/serve_web.sh
./frontend/serve_web.sh
# OU
cd frontend/build/web
python3 -m http.server 8080
```

### Étape 3: Démarrer le Backend

**Terminal séparé:**
```bash
cd backend
pip install -r requirements.txt
python app/run.py
```

### Étape 4: Tester

1. **Sur PC:** Ouvrir `http://localhost:8080`
2. **Sur Téléphone:**
   - Trouver IP du PC: `ipconfig` (Windows) ou `ifconfig` (Linux/Mac)
   - Ouvrir `http://VOTRE_IP:8080` sur le navigateur mobile

---

## Pour Android APK

### Étape 1: Obtenir l'APK

**Via GitHub Actions:**
1. Push sur GitHub
2. Télécharger artifact **android-apk**

**OU demander à quelqu'un de compiler:**
```bash
cd frontend
flutter build apk --release
```

### Étape 2: Installer

1. Transférer `app-release.apk` sur téléphone
2. Activer "Sources inconnues" dans Paramètres Android
3. Installer l'APK

### Étape 3: Configurer Backend

**Important:** Modifier l'URL du backend dans le code avant compilation:
```dart
// Dans chat_screen.dart
static const String _kBackendBaseUrl = 'http://VOTRE_IP_PC:8000';
```

**OU utiliser ngrok:**
```bash
ngrok http 8000
# Utiliser l'URL HTTPS fournie
```

---

## Configuration Backend pour Tests Distants

### Si vous testez depuis un téléphone:

**Méthode 1: IP Locale (Même WiFi)**
```bash
# Trouver IP du PC
ipconfig  # Windows
ifconfig  # Linux/Mac

# Modifier dans chat_screen.dart
static const String _kBackendBaseUrl = 'http://192.168.1.100:8000';
```

**Méthode 2: ngrok (N'importe quel réseau)**
```bash
# Installer ngrok: https://ngrok.com/download
ngrok http 8000

# Copier l'URL HTTPS (ex: https://abc123.ngrok.io)
# Modifier dans chat_screen.dart
static const String _kBackendBaseUrl = 'https://abc123.ngrok.io';
```

---

## Checklist Rapide

- [ ] Obtenir fichiers web/APK (compilation ou GitHub Actions)
- [ ] Servir version web OU installer APK
- [ ] Démarrer backend (`cd backend && python app/run.py`)
- [ ] Configurer URL backend si test depuis téléphone
- [ ] Tester l'application

---

## Besoin d'Aide?

Voir le guide complet: `GUIDE_TEST_SANS_FLUTTER.md`

