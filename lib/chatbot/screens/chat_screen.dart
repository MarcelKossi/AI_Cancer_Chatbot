import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/chat_service.dart';
import '../services/ai_service.dart';
import '../models/message_model.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  static const String _kBackendBaseUrl = 'http://10.0.2.2:8000';

  late final AiService _aiService = AiService(baseUrl: _kBackendBaseUrl);
  late final ChatService _chatService = ChatService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isLoading = false;

  Future<void> _handleSend(String text) async {
    if (text.trim().isEmpty) return;

    final user = _auth.currentUser;
    if (user == null) return;

    // Save user message
    final userMsg = MessageModel(
      id: "",
      content: text,
      isUser: true,
      timestamp: DateTime.now(),
    );

    await _chatService.sendMessage(userMsg);

    _scrollToBottom();
    setState(() => _isLoading = true);

    // Get AI response
    //final aiReply = await _aiService.sendMessage(text);
    final aiReply = await _aiService.getResponse(text);


    // Save AI message
    final botMsg = MessageModel(
      id: "",
      content: aiReply,
      isUser: false,
      timestamp: DateTime.now(),
    );

    await _chatService.sendMessage(botMsg);

    setState(() => _isLoading = false);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 200), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Cancer Assistant'),
        backgroundColor: Colors.teal,
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<MessageModel>>(
              stream: _chatService.messagesStream(),
              builder: (context, snapshot) {
                final messages = snapshot.data ?? [];

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isUser = msg.isUser;

                    return Align(
                      alignment: isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: isUser ? Colors.teal : Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          msg.content,
                          style: TextStyle(
                            color: isUser ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text("AI is typing..."),
            ),

          // Input
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  decoration:
                  const InputDecoration(hintText: "Type your message..."),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.send),
                onPressed: () {
                  _handleSend(_messageController.text);
                  _messageController.clear();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
