import 'package:flutter/material.dart';

import '../../chatbot/models/message_model.dart';
import '../../chatbot/services/chat_service.dart';
import '../../chatbot/services/ai_service.dart';

import '../widgets/chat_bubble.dart';
import '../widgets/chat_input.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String chatTitle;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.chatTitle,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();

  static const String _backendUrl = 'http://10.0.2.2:8000';
  late final AiService _aiService = AiService(baseUrl: _backendUrl);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.chatTitle),
        backgroundColor: Colors.teal,
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<MessageModel>>(
              stream: _chatService.messagesStream(widget.chatId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = snapshot.data!;
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: messages.length,
                  itemBuilder: (context, idx) =>
                      ChatBubble(message: messages[idx]),
                );
              },
            ),
          ),

          ChatInput(
            onSend: _handleSend,
          ),
        ],
      ),
    );
  }

  Future<void> _handleSend(String text) async {
    final userMsg = MessageModel(
      id: DateTime.now().toIso8601String(),
      content: text,
      isUser: true,
      timestamp: DateTime.now(),
    );

    // Save user message only
    await _chatService.sendMessage(widget.chatId, userMsg);

    try {
      final aiResponse = await _aiService.sendMessage(widget.chatId, text);
      debugPrint('🔥 Backend replied: $aiResponse');
      // Do NOT save AI message here — backend already does it
    } catch (e) {
      debugPrint('❌ Error contacting backend: $e');
    }
  }
}