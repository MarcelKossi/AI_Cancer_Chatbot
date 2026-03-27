import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:aicancer/config.dart'; // Import the centralized config

class AiService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  String? _sessionId;

  // CRITICAL FIX: Constructor is now parameterless and uses the centralized config
  AiService() {
    _sessionId = const Uuid().v4();
  }

  // CRITICAL FIX: Renamed method to match what the UI is calling
  Future<void> getResponse(String userMessage) async {
    const baseUrl = AppConfig.backendBaseUrl; // Use the centralized config

    if (baseUrl.isEmpty) {
      // Silently fail if no backend is configured.
      return;
    }

    final user = _auth.currentUser;
    if (user == null) {
      // This should ideally not be reached as UI checks for it, but it's good practice.
      throw Exception('User is not authenticated.');
    }

    final idToken = await user.getIdToken();

    final uri = Uri.parse('$baseUrl/chatbot/message');
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $idToken',
    };
    
    final body = jsonEncode({
      'message': userMessage,
      'session_id': _sessionId,
    });

    try {
      final resp = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));

      if (resp.statusCode != 200) {
        // The backend is responsible for saving the AI's response.
        // If it fails, we throw an exception to be caught by the UI.
        throw Exception('Failed to get AI response. Status: ${resp.statusCode}');
      }
      // On success, we do nothing. The backend saves the message, and the UI's stream will pick it up.
    } catch (e) {
      // Re-throw the exception to be handled by the UI.
      throw Exception('Failed to connect to the AI service: ${e.toString()}');
    }
  }
}
