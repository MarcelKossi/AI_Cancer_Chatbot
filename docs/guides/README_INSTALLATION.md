# 📚 Guide d'Installation Complet

## 🎯 Choisir Votre Méthode

Vous avez **3 options** pour tester l'application:

### Option 1: Flutter + Android Studio (Recommandé pour développement) ⭐
**Pour:** Développement continu avec hot reload
- ✅ Tests rapides et continus
- ✅ Hot reload automatique
- ✅ Émulateur intégré
- ⏱️ Installation: 30-45 minutes

**Guide:** `GUIDE_INSTALLATION_FLUTTER_ANDROID_STUDIO.md`

### Option 2: Version Web (Sans installation Flutter)
**Pour:** Tests rapides sans installation
- ✅ Aucune installation nécessaire
- ✅ Fonctionne sur PC et téléphone
- ⏱️ Compilation: 5-10 minutes (une fois)

**Guide:** `GUIDE_TEST_SANS_FLUTTER.md`

### Option 3: APK Pré-compilé
**Pour:** Installation directe sur téléphone
- ✅ Installation comme une vraie app
- ✅ Pas besoin de navigateur
- ⏱️ Téléchargement: 2-3 minutes

**Guide:** `GUIDE_TEST_SANS_FLUTTER.md` (Section Option B)

---

## 🚀 Démarrage Rapide

### Si vous installez Flutter + Android Studio:

1. **Lire:** `GUIDE_INSTALLATION_FLUTTER_ANDROID_STUDIO.md`
2. **Installer:** Android Studio + Flutter SDK
3. **Configurer:** Émulateur Android
4. **Lancer:** `flutter run`

### Si vous voulez tester rapidement sans installer:

1. **Lire:** `QUICK_START_SANS_FLUTTER.md`
2. **Obtenir:** Fichiers web ou APK (GitHub Actions)
3. **Servir:** Utiliser `serve_web.bat` ou installer APK

---

## 📁 Fichiers de Documentation

| Fichier | Description |
|---------|-------------|
| `GUIDE_INSTALLATION_FLUTTER_ANDROID_STUDIO.md` | Guide complet d'installation Flutter + Android Studio |
| `CONFIGURATION_EMULATEUR.md` | Configuration optimale de l'émulateur |
| `GUIDE_TEST_SANS_FLUTTER.md` | Tester sans installer Flutter |
| `QUICK_START_ANDROID_STUDIO.md` | Démarrage rapide Android Studio |
| `QUICK_START_SANS_FLUTTER.md` | Démarrage rapide sans Flutter |
| `VERIFICATION_INSTALLATION.bat` | Script de vérification de l'installation |

---

## ✅ Checklist d'Installation Flutter

- [ ] Android Studio installé
- [ ] Flutter SDK installé et dans PATH
- [ ] Plugin Flutter installé dans Android Studio
- [ ] Android SDK configuré
- [ ] Émulateur créé et démarré
- [ ] `flutter doctor` sans erreurs
- [ ] Projet ouvert dans Android Studio
- [ ] Backend configuré (`10.0.2.2:8000` pour émulateur)
- [ ] Application lancée avec succès

---

## 🔧 Configuration Backend

**Important:** L'URL du backend doit être configurée selon l'environnement:

```dart
// Émulateur Android
static const String _kBackendBaseUrl = 'http://10.0.2.2:8000';

// Device physique (même WiFi)
static const String _kBackendBaseUrl = 'http://192.168.1.100:8000'; // IP de votre PC

// Web (navigateur)
static const String _kBackendBaseUrl = 'http://localhost:8000';
```

**Trouver l'IP de votre PC:**
```bash
# Windows
ipconfig

# Linux/Mac
ifconfig
```

---

## 🆘 Besoin d'Aide?

1. **Vérifier l'installation:** Exécuter `VERIFICATION_INSTALLATION.bat`
2. **Voir les guides:** Consulter les fichiers `.md` ci-dessus
3. **Dépannage:** Voir section "Dépannage" dans chaque guide

---

## 🎉 Prêt à Commencer!

Choisissez votre méthode et suivez le guide correspondant. Bon développement! 🚀

