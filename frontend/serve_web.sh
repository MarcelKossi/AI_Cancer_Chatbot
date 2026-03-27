#!/bin/bash

set -euo pipefail

cd "$(dirname "$0")"

echo "========================================"
echo "  Serveur Web pour AI Cancer Chatbot"
echo "========================================"
echo ""

# Vérifier si le dossier build/web existe
if [ ! -d "build/web" ]; then
    echo "ERREUR: Le dossier build/web n'existe pas!"
    echo ""
    echo "Vous devez d'abord compiler l'application:"
    echo "  cd frontend"
    echo "  flutter build web --release"
    echo ""
    exit 1
fi

echo "Dossier trouvé: build/web"
echo ""
echo "Démarrage du serveur sur http://localhost:8080"
echo ""
echo "Pour accéder depuis votre téléphone Android:"
echo "  1. Trouvez l'IP de ce PC (ifconfig ou ipconfig)"
echo "  2. Ouvrez http://VOTRE_IP:8080 sur votre téléphone"
echo "  3. Assurez-vous que PC et téléphone sont sur le même WiFi"
echo ""
echo "Appuyez sur Ctrl+C pour arrêter le serveur"
echo ""

cd build/web

# Essayer Python 3 d'abord
if command -v python3 &> /dev/null; then
    echo "Utilisation de Python 3..."
    python3 -m http.server 8080
elif command -v python &> /dev/null; then
    echo "Utilisation de Python..."
    python -m http.server 8080
else
    echo "ERREUR: Python n'est pas installé!"
    echo ""
    echo "Alternatives:"
    echo "  1. Installer Python: https://www.python.org/downloads/"
    echo "  2. Utiliser un autre serveur web"
    echo "  3. Utiliser Node.js: npx http-server -p 8080"
    echo ""
    exit 1
fi

