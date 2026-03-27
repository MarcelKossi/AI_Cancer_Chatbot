# 📱 Configuration Optimale de l'Émulateur Android

## 🎯 Objectif
Configurer l'émulateur pour un affichage optimal dans Android Studio et des performances maximales.

---

## ⚙️ Configuration de l'AVD (Android Virtual Device)

### Configuration Recommandée

**Lors de la création de l'AVD:**

1. **Device:**
   - **Pixel 5** ou **Pixel 6** (bon compromis taille/performance)
   - Éviter les très grandes résolutions (ralentissent)

2. **System Image:**
   - **Android 13 (API 33)** - Tiramisu
   - OU **Android 12 (API 31)** - S
   - **x86_64** (meilleures performances sur PC)

3. **AVD Configuration:**
   ```
   Name: Pixel_5_API_33
   RAM: 4096 MB (4 GB) - Recommandé
   VM heap: 512 MB
   Internal Storage: 2048 MB
   SD Card: 512 MB (optionnel)
   ```

4. **Graphics:**
   - **Hardware - GLES 2.0** (recommandé)
   - OU **Automatic** (si problèmes)

5. **Advanced Settings:**
   - **Multi-Core CPU:** 4 cores (si disponible)
   - **Camera:** None (économise ressources)
   - **Network:** Full (pour accéder au backend)

---

## 🖥️ Affichage dans Android Studio

### Option 1: Fenêtre Flottante (Recommandé)

**Avantages:**
- ✅ Flexibilité totale
- ✅ Peut être placé sur un deuxième écran
- ✅ Taille ajustable

**Configuration:**
1. L'émulateur s'ouvre automatiquement dans une fenêtre séparée
2. **Réduire/Agrandir** selon vos besoins
3. **Placer à côté** d'Android Studio

### Option 2: Vue Intégrée (Android Studio 2022.3+)

**Si disponible:**
1. **View → Tool Windows → Device Manager**
2. Cliquer sur **"..."** à côté de l'émulateur
3. **"Embedded"** → L'émulateur s'affiche dans un panneau

### Option 3: Device Preview Plugin

1. **File → Settings → Plugins**
2. Rechercher **"Device Preview"**
3. Installer
4. **View → Tool Windows → Device Preview**
5. L'émulateur s'affiche dans un panneau latéral

---

## 🚀 Optimisation des Performances

### 1. Activer l'Accélération Matérielle (HAXM)

**Pour Intel:**
1. **File → Settings → Android SDK → SDK Tools**
2. Cocher **"Intel x86 Emulator Accelerator (HAXM installer)"**
3. Installer
4. **Redémarrer le PC**

**Vérifier:**
```bash
# Dans PowerShell (Admin)
Get-WmiObject Win32_Processor | Select-Object Name
```

### 2. Augmenter la RAM de l'AVD

1. **Device Manager → Éditer l'AVD (icône crayon)**
2. **Show Advanced Settings**
3. **RAM:** 4096 MB (au lieu de 2048)
4. **VM heap:** 512 MB
5. **Sauvegarder**

### 3. Réduire la Résolution

**Si l'émulateur est lent:**
1. **Device Manager → Éditer l'AVD**
2. Choisir un device plus petit (ex: **Pixel 4** au lieu de Pixel 6)
3. Résolution plus basse = meilleures performances

### 4. Fermer les Applications Inutiles

- Fermer Chrome (si beaucoup d'onglets)
- Fermer les autres IDE
- Libérer de la RAM

---

## 🔧 Configuration Réseau pour Backend

### Accéder au Backend depuis l'Émulateur

**Important:** L'émulateur Android utilise une adresse IP spéciale pour accéder à `localhost` du PC.

**Configuration dans le code:**
```dart
// Dans chat_screen.dart
// Pour émulateur Android:
static const String _kBackendBaseUrl = 'http://10.0.2.2:8000';

// Pour device physique (même WiFi):
static const String _kBackendBaseUrl = 'http://192.168.1.100:8000'; // IP de votre PC
```

**Explication:**
- `10.0.2.2` = Adresse spéciale de l'émulateur pour accéder à `localhost` du PC hôte
- `localhost` ou `127.0.0.1` ne fonctionne PAS depuis l'émulateur

### Tester la Connexion

**Depuis l'émulateur:**
1. Ouvrir le navigateur dans l'émulateur
2. Aller sur: `http://10.0.2.2:8000`
3. Vous devriez voir la réponse du backend

---

## 📐 Tailles d'Écran Recommandées

### Pour Développement

| Device | Résolution | RAM | Usage |
|--------|------------|-----|-------|
| Pixel 5 | 1080x2340 | 4 GB | ✅ Recommandé |
| Pixel 4 | 1080x2280 | 4 GB | ✅ Bon compromis |
| Pixel 6 | 1080x2400 | 4 GB | ✅ Si écran large |
| Nexus 5X | 1080x1920 | 2 GB | ⚠️ Plus lent |

**Recommandation:** **Pixel 5** - Bon équilibre taille/performance

---

## 🎨 Personnalisation de l'Affichage

### Changer la Taille de l'Émulateur

**Dans la fenêtre de l'émulateur:**
1. **Cliquer sur les trois points** (⋮) en bas
2. **Settings → Advanced**
3. **Window size:** Choisir une taille (ex: 50%, 75%, 100%)
4. **Apply**

### Rotation de l'Écran

**Raccourcis clavier:**
- `Ctrl + F11` → Rotation portrait/paysage
- `Ctrl + F12` → Rotation alternative

### Captures d'Écran

**Dans Android Studio:**
- **View → Tool Windows → Logcat**
- Cliquer sur l'icône **📷** (camera) dans la barre d'outils

---

## 🔄 Hot Reload et Hot Restart

### Hot Reload (Rapide)

**Pendant que l'app tourne:**
- Appuyer sur **`r`** dans le terminal
- OU cliquer sur l'icône **🔄** dans Android Studio
- **Temps:** < 1 seconde

**Ce qui est rechargé:**
- ✅ Changements de UI
- ✅ Modifications de code Dart
- ❌ Variables d'état initiales
- ❌ Imports

### Hot Restart (Complet)

**Pendant que l'app tourne:**
- Appuyer sur **`R`** (majuscule) dans le terminal
- OU cliquer sur l'icône **🔄** avec flèche dans Android Studio
- **Temps:** 2-5 secondes

**Ce qui est rechargé:**
- ✅ Tout le code
- ✅ État initial
- ✅ Imports

### Activer Hot Reload Automatique

**Android Studio:**
1. **File → Settings → Languages & Frameworks → Flutter**
2. ✅ Cocher **"Enable hot reload on save"**
3. Maintenant, chaque sauvegarde déclenche automatiquement le hot reload!

---

## 📊 Monitoring des Performances

### Afficher l'Overlay de Performance

**Dans le code:**
```dart
// Dans main.dart ou MaterialApp
MaterialApp(
  showPerformanceOverlay: true, // Affiche les FPS
  // ...
)
```

**OU via Android Studio:**
1. **Run → Flutter → Show Performance Overlay**

### Voir les Logs

**Android Studio:**
- **View → Tool Windows → Run** (en bas)
- Voir les logs de l'application en temps réel

**Terminal:**
```bash
flutter run --verbose
```

---

## 🐛 Problèmes Courants

### Émulateur ne démarre pas

**Solutions:**
1. Vérifier que **HAXM** est installé
2. Vérifier que **Virtualization** est activé dans le BIOS
3. Redémarrer le PC
4. Créer un nouvel AVD

### Émulateur très lent

**Solutions:**
1. Augmenter la **RAM** (4 GB minimum)
2. Activer **HAXM**
3. Réduire la **résolution**
4. Fermer d'autres applications
5. Utiliser **Cold Boot** au lieu de Quick Boot

### L'app ne se connecte pas au backend

**Solutions:**
1. Vérifier que backend est démarré (`cd backend && python app/run.py`)
2. Utiliser `10.0.2.2:8000` au lieu de `localhost:8000`
3. Vérifier le firewall Windows
4. Tester dans le navigateur de l'émulateur: `http://10.0.2.2:8000`

---

## ✅ Checklist de Configuration

- [ ] AVD créé avec configuration optimale
- [ ] RAM: 4 GB minimum
- [ ] HAXM installé et activé
- [ ] Émulateur démarre rapidement (< 30 secondes)
- [ ] Hot reload fonctionne
- [ ] Backend accessible depuis l'émulateur (`10.0.2.2:8000`)
- [ ] Affichage configuré selon préférences
- [ ] Performance acceptable (pas de lag)

---

## 🎯 Workflow Optimal

1. **Démarrer l'émulateur** (une fois par session)
2. **Démarrer le backend** (`cd backend && python app/run.py`)
3. **Lancer l'app** (`flutter run`)
4. **Placer l'émulateur** à côté d'Android Studio
5. **Coder → Sauvegarder → Hot Reload automatique** ✅
6. **Tester immédiatement** sur l'émulateur

**Résultat:** Développement rapide et efficace! 🚀

