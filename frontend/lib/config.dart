class AppConfig {
  // Get backend URL from environment variables.
  // Fallback to local emulator URL for development.
  //
  // To run with a custom URL:
  // flutter run --dart-define="BACKEND_URL=http://your-custom-url.com"
  static const String backendBaseUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
}
