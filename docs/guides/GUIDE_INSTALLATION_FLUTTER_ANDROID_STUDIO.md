# 📱 Guide d'Installation Flutter + Android Studio

## 🎯 Objectif
Installer Flutter avec Android Studio pour tester continuellement l'application avec l'émulateur Android affiché dans l'IDE.

---

## 📋 Prérequis

- **Windows 10/11** (ou Linux/Mac)
- **8 GB RAM minimum** (16 GB recommandé)
- **20 GB d'espace disque libre**
- **Connexion Internet stable**

---

## 🔧 Étape 1: Installer Android Studio

### 1.1 Télécharger Android Studio

1. Aller sur: https://developer.android.com/studio
2. Cliquer sur **"Download Android Studio"**
3. Télécharger la version pour Windows (fichier `.exe`)

### 1.2 Installer Android Studio

1. **Lancer l'installateur**
2. **Suivre l'assistant d'installation:**
   - ✅ Cocher "Android SDK"
   - ✅ Cocher "Android SDK Platform"
   - ✅ Cocher "Android Virtual Device"
   - ✅ Cocher "Performance (Intel HAXM)" si disponible
3. **Choisir le dossier d'installation** (par défaut: `C:\Program Files\Android\Android Studio`)
4. **Cliquer sur "Install"**
5. **Attendre la fin de l'installation** (peut prendre 10-15 minutes)

### 1.3 Premier Lancement

1. **Lancer Android Studio**
2. **Choisir "Standard"** lors de la configuration initiale
3. **Accepter les licences** Android SDK
4. **Attendre le téléchargement** des composants (peut prendre 20-30 minutes)

---

## 📦 Étape 2: Installer Flutter

### 2.1 Télécharger Flutter

1. Aller sur: https://flutter.dev/docs/get-started/install/windows
2. **Télécharger le SDK Flutter** (fichier ZIP, ~1 GB)
3. **Extraire le ZIP** dans un dossier (ex: `C:\src\flutter`)
   - ⚠️ **IMPORTANT:** Ne pas extraire dans `C:\Program Files\` (problèmes de permissions)

### 2.2 Ajouter Flutter au PATH

**Windows:**

1. **Ouvrir "Variables d'environnement":**
   - Appuyer sur `Win + R`
   - Taper `sysdm.cpl` et Entrée
   - Onglet "Avancé" → "Variables d'environnement"

2. **Modifier la variable PATH:**
   - Sélectionner "Path" dans "Variables système"
   - Cliquer sur "Modifier"
   - Cliquer sur "Nouveau"
   - Ajouter: `C:\src\flutter\bin` (ou votre chemin)
   - Cliquer sur "OK" partout

3. **Vérifier l'installation:**
   - Ouvrir un **nouveau** PowerShell ou CMD
   - Taper: `flutter --version`
   - Vous devriez voir la version de Flutter

### 2.3 Vérifier les Prérequis

```bash
flutter doctor
```

**Résoudre les problèmes courants:**

- **Android toolchain:** Installer via Android Studio (voir ci-dessous)
- **VS Code:** Optionnel (peut être ignoré)
- **Chrome:** Installer Chrome pour tester sur web

---

## 🛠️ Étape 3: Configurer Android Studio pour Flutter

### 3.1 Installer le Plugin Flutter

1. **Ouvrir Android Studio**
2. **File → Settings** (ou `Ctrl + Alt + S`)
3. **Plugins** → Rechercher "Flutter"
4. **Installer "Flutter"** (installe aussi "Dart" automatiquement)
5. **Redémarrer Android Studio**

### 3.2 Configurer Android SDK

1. **File → Settings → Appearance & Behavior → System Settings → Android SDK**
2. **Onglet "SDK Platforms":**
   - ✅ Cocher "Android 13.0 (Tiramisu)" ou plus récent
   - ✅ Cocher "Android 12.0 (S)" (recommandé)
   - Cliquer sur "Apply"

3. **Onglet "SDK Tools":**
   - ✅ Cocher "Android SDK Build-Tools"
   - ✅ Cocher "Android SDK Command-line Tools"
   - ✅ Cocher "Android SDK Platform-Tools"
   - ✅ Cocher "Android Emulator"
   - ✅ Cocher "Google Play services"
   - ✅ Cocher "Intel x86 Emulator Accelerator (HAXM installer)" (si Intel)
   - Cliquer sur "Apply"

4. **Attendre le téléchargement** (peut prendre 15-20 minutes)

---

## 📱 Étape 4: Créer un Émulateur Android

### 4.1 Créer un AVD (Android Virtual Device)

1. **Dans Android Studio:**
   - **Tools → Device Manager** (ou icône dans la barre latérale)
   - Cliquer sur **"Create Device"**

2. **Choisir un appareil:**
   - Sélectionner **"Phone"** → **"Pixel 5"** (ou Pixel 6)
   - Cliquer sur **"Next"**

3. **Choisir une image système:**
   - Sélectionner **"Tiramisu" (API 33)** ou **"S" (API 31)**
   - Si pas téléchargé, cliquer sur **"Download"**
   - Cliquer sur **"Next"**

4. **Configurer l'AVD:**
   - **AVD Name:** `Pixel_5_API_33` (ou votre choix)
   - **Graphics:** "Hardware - GLES 2.0" (recommandé)
   - **RAM:** 2048 MB (minimum) ou 4096 MB (recommandé)
   - Cliquer sur **"Finish"**

### 4.2 Démarrer l'Émulateur

1. **Dans Device Manager:**
   - Cliquer sur **▶️ Play** à côté de votre AVD
   - Attendre le démarrage (première fois: 2-3 minutes)

2. **Vérifier que l'émulateur fonctionne:**
   - L'émulateur devrait s'ouvrir dans une fenêtre séparée
   - Vous devriez voir l'écran d'accueil Android

---

## 🚀 Étape 5: Configurer le Projet Flutter

### 5.1 Ouvrir le Projet dans Android Studio

1. **File → Open**
2. **Naviguer vers:** `E:\AI_Cancer_Chatbot\frontend`
3. **Cliquer sur "OK"**

### 5.2 Installer les Dépendances

**Dans le terminal d'Android Studio (en bas):**

```bash
flutter pub get
```

### 5.3 Vérifier les Devices Disponibles

```bash
flutter devices
```

Vous devriez voir votre émulateur listé, par exemple:
```
Pixel_5_API_33 • emulator-5554 • android-x86 • Android 13 (API 33) (emulator)
```

---

## 🎮 Étape 6: Lancer l'Application

### 6.1 Méthode 1: Via Android Studio

1. **Sélectionner l'émulateur** dans le menu déroulant en haut
2. **Cliquer sur le bouton ▶️ Run** (ou `Shift + F10`)
3. **Attendre la compilation** (première fois: 5-10 minutes)
4. **L'app se lance automatiquement** sur l'émulateur

### 6.2 Méthode 2: Via Terminal

```bash
cd E:\AI_Cancer_Chatbot\frontend
flutter run
```

**Si plusieurs devices:**
```bash
flutter run -d emulator-5554
```

### 6.3 Hot Reload (Rechargement Rapide)

**Pendant que l'app tourne:**
- Appuyer sur **`r`** dans le terminal → Hot reload (rapide)
- Appuyer sur **`R`** → Hot restart (redémarrage complet)
- Appuyer sur **`q`** → Quitter

---

## 🔄 Étape 7: Configuration pour Tests Continus

### 7.1 Activer le Hot Reload Automatique

**Dans Android Studio:**
1. **File → Settings → Languages & Frameworks → Flutter**
2. ✅ Cocher **"Enable hot reload on save"**
3. ✅ Cocher **"Show performance overlay"** (optionnel, pour debug)

### 7.2 Configurer le Backend

**Important:** Le backend doit être démarré pour que l'app fonctionne.

**Terminal séparé:**
```bash
cd E:\AI_Cancer_Chatbot\backend
pip install -r requirements.txt
python app/run.py
```

**Vérifier l'URL dans le code:**
```dart
// Dans chat_screen.dart
static const String _kBackendBaseUrl = 'http://10.0.2.2:8000';
```

**Note:** `10.0.2.2` est l'adresse spéciale pour accéder à `localhost` depuis l'émulateur Android.

### 7.3 Workflow de Développement

1. **Démarrer l'émulateur** (une fois)
2. **Démarrer le backend** (`cd backend && python app/run.py`)
3. **Lancer l'app** (`flutter run`)
4. **Modifier le code** → Sauvegarder → **Hot reload automatique** ✅
5. **Tester les changements** immédiatement

---

## 📺 Afficher l'Émulateur dans l'IDE

### Option 1: Fenêtre Flottante (Par Défaut)

L'émulateur s'ouvre dans une **fenêtre séparée** par défaut. Vous pouvez:
- **Réduire/Agrandir** la fenêtre
- **Placer à côté** d'Android Studio
- **Utiliser deux écrans** (émulateur sur un écran, code sur l'autre)

### Option 2: Intégrer dans Android Studio

1. **View → Tool Windows → Device Manager**
2. **Cliquer sur l'icône "..."** à côté de l'émulateur
3. **"Show on Top"** → L'émulateur reste visible

### Option 3: Utiliser le Device Preview (Plugin)

1. **File → Settings → Plugins**
2. Rechercher **"Device Preview"**
3. Installer le plugin
4. **View → Tool Windows → Device Preview**

---

## 🐛 Dépannage

### Problème: "No devices found"

**Solution:**
```bash
# Vérifier que l'émulateur est démarré
flutter devices

# Si pas d'émulateur, le démarrer depuis Android Studio
# Tools → Device Manager → ▶️ Play
```

### Problème: "Android toolchain not found"

**Solution:**
1. **File → Settings → Android SDK**
2. Vérifier que **Android SDK Platform-Tools** est installé
3. Relancer `flutter doctor`

### Problème: "HAXM not installed" (Intel)

**Solution:**
1. **File → Settings → Android SDK → SDK Tools**
2. Cocher **"Intel x86 Emulator Accelerator (HAXM installer)"**
3. Installer
4. **Redémarrer le PC** si demandé

### Problème: Émulateur lent

**Solutions:**
- Augmenter la **RAM** de l'AVD (4096 MB)
- Activer **Hardware acceleration** (HAXM)
- Réduire la **résolution** de l'émulateur
- Fermer d'autres applications

### Problème: "Cannot connect to backend"

**Solution:**
- Vérifier que backend est démarré
- Utiliser `10.0.2.2:8000` au lieu de `localhost:8000`
- Vérifier le firewall Windows

---

## ✅ Checklist d'Installation

- [ ] Android Studio installé
- [ ] Flutter SDK installé et dans PATH
- [ ] Plugin Flutter installé dans Android Studio
- [ ] Android SDK configuré (Platforms + Tools)
- [ ] Émulateur Android créé et démarré
- [ ] `flutter doctor` sans erreurs critiques
- [ ] Projet ouvert dans Android Studio
- [ ] `flutter pub get` exécuté
- [ ] `flutter devices` montre l'émulateur
- [ ] Application lancée avec succès

---

## 🎯 Commandes Utiles

```bash
# Vérifier l'installation
flutter doctor

# Voir les devices disponibles
flutter devices

# Installer les dépendances
flutter pub get

# Lancer l'app
flutter run

# Lancer sur un device spécifique
flutter run -d emulator-5554

# Build pour release
flutter build apk

# Nettoyer le projet
flutter clean

# Analyser le code
flutter analyze
```

---

## 📚 Ressources

- **Documentation Flutter:** https://flutter.dev/docs
- **Documentation Android Studio:** https://developer.android.com/studio
- **Guide Flutter pour Windows:** https://flutter.dev/docs/get-started/install/windows

---

## 🎉 Félicitations!

Vous êtes maintenant prêt à développer et tester continuellement votre application Flutter avec Android Studio!

**Workflow recommandé:**
1. Émulateur toujours démarré
2. Backend toujours démarré
3. Code → Save → Hot Reload automatique → Test immédiat ✅

