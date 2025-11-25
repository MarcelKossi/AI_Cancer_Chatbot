import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

/// AI service that delegates messages to an external backend.
///
/// Configure [baseUrl] to point to your chatbot backend (e.g. https://api.example.com).
/// The service will include the Firebase ID token (if available) in the `Authorization` header
/// as a Bearer token so the backend can verify the user.
class AiService {
  final String baseUrl;
  final FirebaseAuth _auth;
  String? _sessionId;

  /// When [baseUrl] is null or empty we fall back to the default (emulator host).
  /// This keeps backwards compatibility with older callers that relied on the hardcoded URL.
  AiService({String? baseUrl, FirebaseAuth? auth})
      : baseUrl = (baseUrl ?? const String.fromEnvironment(
                'CHATBOT_BASE_URL',
                defaultValue: 'http://10.0.2.2:8000',
              ))
            .trim(),
        _auth = auth ?? FirebaseAuth.instance {
    _sessionId = const Uuid().v4();
  }

  /// Send [userMessage] to the backend and return a formatted reply.
  ///
  /// Backend endpoint: POST /chatbot/message
  /// Returns prediction result with risk_label and risk_score.
  Future<String> sendMessage(String userMessage) async {
    if (baseUrl.isEmpty) return _fallbackResponse(userMessage);

    try {
      // Try to include Firebase ID token for authentication (if user signed in)
      String? idToken;
      final user = _auth.currentUser;
      if (user != null) {
        idToken = await user.getIdToken();
      }

      final uri = Uri.parse('$baseUrl/chatbot/message');
      final headers = {
        'Content-Type': 'application/json',
      };
      if (idToken != null) headers['Authorization'] = 'Bearer $idToken';

      final body = jsonEncode({
        'message': userMessage,
        'text': userMessage,
        'session_id': _sessionId,
        'type': 'text',
      });
      final resp = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        // Extract prediction result for user-friendly reply
        final prediction = data['prediction'] as Map<String, dynamic>?;
        if (prediction != null) {
          final riskLabel = prediction['risk_label'] as String?;
          final riskScore = prediction['risk_score'] as num?;
          final scoring = data['scoring'] as Map<String, dynamic>?;
          final matched = scoring?['matched'] as List?;

          // Build friendly response
          String reply = 'Analysis complete. ';
          if (matched != null && matched.isNotEmpty) {
            reply += 'Symptoms detected: ${matched.join(", ")}. ';
          }
          if (riskLabel != null) {
            reply += 'Risk level: $riskLabel';
            if (riskScore != null) {
              reply += ' (score: ${(riskScore).toStringAsFixed(2)})';
            }
            reply += '. Please consult a healthcare professional for accurate diagnosis.';
          }
          return reply.isNotEmpty ? reply : _fallbackResponse(userMessage);
        }
        return _fallbackResponse(userMessage);
      } else {
        return _fallbackResponse(userMessage);
      }
    } catch (e) {
      // On any error, return a friendly fallback so UX remains smooth
      return _fallbackResponse(userMessage);
    }
  }

  String _fallbackResponse(String userMessage) {
    final lower = userMessage.toLowerCase();
    if (lower.contains('hello') || lower.contains('hi')) {
      return 'Hello! How can I assist you with cancer-related questions or your health today?';
    }
    if (lower.contains('risk') || lower.contains('chance')) {
      return 'For risk estimation, please use the Cancer Analysis tool in the app — I can guide you through symptoms and lifestyle questions.';
    }
    return 'AI: I received "$userMessage". (This is a placeholder response — integrate a backend to produce medical advice.)';
  }

  /// Backwards compatibility with older code that expects `getResponse`.
  Future<String> getResponse(String userMessage) => sendMessage(userMessage);
}
