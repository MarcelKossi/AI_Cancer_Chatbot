@echo off
setlocal
REM Always run from this script's directory (frontend/)
cd /d "%~dp0"

echo ========================================
echo   Serveur Web pour AI Cancer Chatbot
echo ========================================
echo.

REM Vérifier si le dossier build/web existe
if not exist "build\web" (
    echo ERREUR: Le dossier build/web n'existe pas!
    echo.
    echo Vous devez d'abord compiler l'application:
    echo   cd frontend
    echo   flutter build web --release
    echo.
    pause
    exit /b 1
)

echo Dossier trouve: build\web
echo.
echo Demarrage du serveur sur http://localhost:8080
echo.
echo Pour acceder depuis votre telephone Android:
echo   1. Trouvez l'IP de ce PC (ipconfig)
echo   2. Ouvrez http://VOTRE_IP:8080 sur votre telephone
echo   3. Assurez-vous que PC et telephone sont sur le meme WiFi
echo.
echo Appuyez sur Ctrl+C pour arreter le serveur
echo.

cd build\web

REM Essayer Python 3 d'abord
python --version >nul 2>&1
if %errorlevel% == 0 (
    echo Utilisation de Python 3...
    python -m http.server 8080
) else (
    REM Essayer Python 2
    python2 --version >nul 2>&1
    if %errorlevel% == 0 (
        echo Utilisation de Python 2...
        python2 -m SimpleHTTPServer 8080
    ) else (
        echo ERREUR: Python n'est pas installe!
        echo.
        echo Alternatives:
        echo   1. Installer Python: https://www.python.org/downloads/
        echo   2. Utiliser un autre serveur web (XAMPP, WAMP, etc.)
        echo   3. Copier le contenu de build/web dans un serveur web existant
        echo.
        pause
        exit /b 1
    )
)

endlocal

