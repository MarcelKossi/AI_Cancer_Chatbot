import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AiService {
  final String baseUrl;
  final FirebaseAuth _auth;

  AiService({String? baseUrl, FirebaseAuth? auth})
      : baseUrl = (baseUrl ??
      const String.fromEnvironment('CHATBOT_BASE_URL',
          defaultValue: 'http://10.0.2.2:8000'))
      .trim(),
        _auth = auth ?? FirebaseAuth.instance;

  /// Correct signature:
  /// chatId → session_id sent to backend
  /// userMessage → user's text
  Future<String> sendMessage(String chatId, String userMessage) async {
    try {
      final user = _auth.currentUser;
      final idToken = await user?.getIdToken();

      final uri = Uri.parse('$baseUrl/chatbot/message');
      final headers = {'Content-Type': 'application/json'};
      if (idToken != null) {
        headers['Authorization'] = 'Bearer $idToken';
      }

      final body = jsonEncode({
        'session_id': chatId,
        'message': userMessage,
        'text': userMessage,
        'type': 'text',
      });

      final response = await http
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['message'] != null) {
          return decoded['message'];
        }
        return "AI: missing response field.";
      }

      return _fallback(userMessage);
    } catch (e) {
      return _fallback(userMessage);
    }
  }

  String _fallback(String text) {
    return 'AI: Backend unreachable. I received "$text".';
  }
}
