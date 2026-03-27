@echo off
setlocal
REM Always run from this script's directory (frontend/)
cd /d "%~dp0"

echo ========================================
echo   Verification Installation Flutter
echo ========================================
echo.

echo [1/5] Verification Flutter...
flutter --version
if %errorlevel% neq 0 (
    echo ERREUR: Flutter n'est pas installe ou pas dans PATH
    pause
    exit /b 1
)
echo OK: Flutter installe
echo.

echo [2/5] Verification Android Studio...
where studio64.exe >nul 2>&1
if %errorlevel% neq 0 (
    echo ATTENTION: Android Studio peut ne pas etre dans PATH
    echo Verifiez manuellement que Android Studio est installe
) else (
    echo OK: Android Studio trouve
)
echo.

echo [3/5] Verification Flutter Doctor...
flutter doctor
echo.

echo [4/5] Verification Devices...
flutter devices
echo.

echo [5/5] Verification Projet...
cd /d "%~dp0" 2>nul
if %errorlevel% neq 0 (
    echo ERREUR: Dossier projet non trouve
    echo Assurez-vous d'etre dans le dossier frontend/ du repo
    pause
    exit /b 1
)

flutter pub get
if %errorlevel% neq 0 (
    echo ERREUR: flutter pub get a echoue
    pause
    exit /b 1
)
echo OK: Dependances installees
echo.

echo ========================================
echo   Verification Terminee
echo ========================================
echo.
echo Prochaines etapes:
echo   1. Demarrer l'emulateur Android
echo   2. Demarrer le backend: cd ..\backend ^&^& pip install -r requirements.txt ^&^& python app\run.py
echo   3. Lancer l'app: flutter run
echo.
pause

endlocal

