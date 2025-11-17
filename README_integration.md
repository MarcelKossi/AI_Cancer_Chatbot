Integration notes — running backend for mobile device testing

Goal

Make the backend reachable by a physical Android device so the Flutter frontend can call endpoints (e.g. `/chatbot/message`). Provide options that work when the phone is connected via USB to the backend machine and when the phone is on the same local network.

Summary of options

A — Recommended: run backend on the same laptop where you will install/run the Flutter app (or connect the device via USB + adb). Use `adb reverse` to map device port 8000 -> host:8000 so the app can use `http://localhost:8000`.

B — If the phone and backend are on the same Wi‑Fi network, start the backend on host 0.0.0.0 and point the Flutter app to http://<HOST_IP>:8000.

C — If you must move code via USB to another machine that has the phone, build the Flutter APK and copy the .apk to the other laptop/USB stick and install it manually.

Prerequisites

- Python venv activated or use the provided venv. Example python path in this repo:
  E:/AI_Cancer_Chatbot/venv/Scripts/python.exe
- Uvicorn and dependencies installed (requirements.txt)
- If you want to use Firestore production (real project), ensure `config/serviceAccountKey.json` exists and `.env` has FIREBASE_CREDENTIALS_PATH pointing to it.
- If you want to use the Firestore emulator locally, set FIREBASE_EMULATOR_ENABLED=1 and FIREBASE_EMULATOR_HOST=localhost:8080 (or the emulator host:port).
- For mobile: Android device with USB debugging enabled and `adb` available.

Step-by-step: run backend accessible by Android device on the same machine (with adb reverse)

1) Ensure `.env` is present and contains either:

- Production Firestore (service account):
  FIREBASE_CREDENTIALS_PATH=config/serviceAccountKey.json

OR

- Emulator (local):
  FIREBASE_EMULATOR_ENABLED=1
  FIREBASE_EMULATOR_HOST=localhost:8080

2) Start the backend (PowerShell):

```powershell
# from repo root
E:/AI_Cancer_Chatbot/venv/Scripts/python.exe -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Note: `--host 0.0.0.0` makes the server listen on all interfaces. If you want to restrict to local, use `--host 127.0.0.1` and use adb reverse (next step).

3) Connect Android device via USB and run adb reverse (maps device port -> host port):

```powershell
# host machine (where backend runs)
adb devices  # verify device connected
adb reverse tcp:8000 tcp:8000
```

After `adb reverse`, the app running on the device can call `http://localhost:8000` and it will reach the backend on the host.

4) Configure the Flutter app to use the backend URL:

- In your Flutter project, set the base URL to `http://localhost:8000` while testing with `adb reverse`.
- If you will call backend via host IP, set it to `http://<HOST_IP>:8000`.

Example Dart constant (put in a config file):

```dart
const String BACKEND_BASE = 'http://localhost:8000';
// or
// const String BACKEND_BASE = 'http://192.168.1.20:8000';
```

5) Authentication flow (recommended):

- The mobile app should sign-in users with Firebase Auth as usual (same Firebase project as the backend).
- Before calling backend endpoints that require auth, get the Firebase ID token:

```dart
final user = FirebaseAuth.instance.currentUser;
final idToken = await user?.getIdToken();

final response = await http.post(
  Uri.parse('$BACKEND_BASE/chatbot/message'),
  headers: {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $idToken',
  },
  body: jsonEncode({'message': 'I have a lump in my neck'}),
);
```

- The backend will verify the ID token using the Admin SDK and allow access.

6) Build & copy APK (if you want to move app via USB/USB stick):

```powershell
# build release APK
cd path/to/flutter/project
flutter build apk --release
# artifact: build/app/outputs/flutter-apk/app-release.apk
```

- Copy `app-release.apk` to your USB stick. On the phone, enable installation from unknown sources and install the apk using a file manager.

Alternative: install directly from the dev machine (faster):

```powershell
# with device attached
flutter install
# or
flutter run --release -d <device-id>
```

7) Test with a quick POST (PowerShell) to confirm backend is reachable before running the app:

```powershell
$body = @{ message = "Quick test from phone" } | ConvertTo-Json
Invoke-RestMethod -Uri http://localhost:8000/chatbot/message -Method POST -Body $body -ContentType 'application/json'
```

If you used adb reverse, call `localhost:8000` from device. If you used host IP mapping, replace with `http://<HOST_IP>:8000`.

Notes on Firestore emulator running on a different laptop

- If the Firestore emulator is running on another machine (UI dev's laptop), the backend on your laptop won't reach it unless the emulator is bound to a network interface and you point the backend to `FIREBASE_EMULATOR_HOST=<emulator_ip>:8080` and the emulator's port is reachable from the backend machine. This is error-prone — easier to run emulator locally on the backend machine for integration testing.

Windows Firewall

- If your phone calls the backend via the host IP, make sure Windows Firewall allows inbound connections on port 8000, or temporarily disable firewall for that port while testing. To open the port:

1. Open Windows Defender Firewall > Advanced Settings.
2. Add inbound rule for TCP port 8000 and allow it for Private network profiles.

Security reminder

- `config/serviceAccountKey.json` contains sensitive credentials. Do NOT commit this file to a public repo. Remove it before pushing or add it to .gitignore and provide it via secure channel.

Next recommended improvements

- Add a small runtime config in the Flutter app (or remote config) so the backend base URL is easy to change for testing.
- Add a consistent ordered feature vector builder on the backend so your ML model always receives features in the same order.
- Add a short integration test that runs the backend against the local emulator.

If you'd like, I can:
- (1) Add the ordered feature vector implementation to the backend and wire the model to use it.
- (2) Add an integration script that runs emulator + backend and a pytest that exercises `/chatbot/message`.
- (3) Add a small `flutter_example/` with a minimal app demonstrating the auth → call flow.

Tell me which of the three you want me to do next, and I'll implement it now.
