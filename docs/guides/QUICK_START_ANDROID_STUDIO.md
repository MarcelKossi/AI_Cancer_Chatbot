# 🚀 Démarrage Rapide - Android Studio

## Installation Express (30-45 minutes)

### 1. Installer Android Studio
- Télécharger: https://developer.android.com/studio
- Installer avec options par défaut
- Accepter les licences SDK

### 2. Installer Flutter
- Télécharger: https://flutter.dev/docs/get-started/install/windows
- Extraire dans `C:\src\flutter`
- Ajouter `C:\src\flutter\bin` au PATH Windows

### 3. Configurer Android Studio
- **Plugins:** Installer "Flutter" (installe aussi "Dart")
- **SDK:** Installer Android SDK Platform-Tools
- Redémarrer Android Studio

### 4. Créer l'Émulateur
- **Tools → Device Manager → Create Device**
- Choisir **Pixel 5** avec **Android 13 (API 33)**
- RAM: **4 GB**
- Cliquer sur **▶️ Play** pour démarrer

### 5. Ouvrir le Projet
- **File → Open** → `E:\AI_Cancer_Chatbot\frontend`
- **Terminal:** `flutter pub get`

### 6. Lancer l'App
- Sélectionner l'émulateur dans le menu déroulant
- Cliquer sur **▶️ Run** (ou `Shift + F10`)

---

## Configuration Backend pour Émulateur

**Important:** Modifier l'URL du backend dans `chat_screen.dart`:

```dart
// Pour émulateur Android:
static const String _kBackendBaseUrl = 'http://10.0.2.2:8000';
```

**Puis démarrer le backend:**
```bash
cd backend
python app/run.py
```

---

## Hot Reload Automatique

**Activer:**
1. **File → Settings → Languages & Frameworks → Flutter**
2. ✅ Cocher **"Enable hot reload on save"**

**Maintenant:** Code → Save → Hot Reload automatique! ✅

---

## Commandes Utiles

```bash
# Vérifier l'installation
flutter doctor

# Voir les devices
flutter devices

# Lancer l'app
flutter run

# Hot reload (pendant l'exécution)
# Appuyer sur 'r' dans le terminal

# Hot restart
# Appuyer sur 'R' dans le terminal
```

---

## Dépannage Rapide

**"No devices found":**
- Démarrer l'émulateur depuis Device Manager

**"Cannot connect to backend":**
- Utiliser `10.0.2.2:8000` au lieu de `localhost:8000`

**Émulateur lent:**
- Augmenter RAM à 4 GB
- Activer HAXM (Intel)

---

## Guides Complets

- **Installation détaillée:** `GUIDE_INSTALLATION_FLUTTER_ANDROID_STUDIO.md`
- **Configuration émulateur:** `CONFIGURATION_EMULATEUR.md`

