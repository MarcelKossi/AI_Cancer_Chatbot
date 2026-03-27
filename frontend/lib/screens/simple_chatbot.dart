import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'CancerAnalysisReports.dart';
import 'CancerAnalysisScreenForm.dart'; // Import the new reports screen

class SimpleChatbot extends StatefulWidget {
  const SimpleChatbot({super.key});

  @override
  State<SimpleChatbot> createState() => _SimpleChatbotState();
}

class _SimpleChatbotState extends State<SimpleChatbot> {
  final TextEditingController _controller = TextEditingController();
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final user = _auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please sign in to use the chatbot')));
      return;
    }

    setState(() => _sending = true);
    _controller.clear();

    final now = DateTime.now();

    // Add user message to chat_messages
    await _firestore.collection('chat_messages').add({
      'uid': user.uid,
      'from': 'user',
      'text': text,
      'createdAt': now,
    });

    // Simple mock prediction logic (kept for quick symptom checks)
    final prediction = _mockPredict(text);

    // Add bot response to chat_messages
    await _firestore.collection('chat_messages').add({
      'uid': user.uid,
      'from': 'bot',
      'text': prediction,
      'createdAt': DateTime.now().add(const Duration(seconds: 1)), // Slight delay
    });

    // --- NEW: Add a second, structured message with the CTA ---
    await _firestore.collection('chat_messages').add({
      'uid': user.uid,
      'from': 'bot_cta', // Custom type for the actionable message
      'text': "For a more accurate, data-driven assessment, please use our dedicated tool. Tap the button below to start the structured analysis.",
      'createdAt': DateTime.now().add(const Duration(seconds: 2)), // Delay CTA
    });
    // --- END NEW ---

    // Note: The predictions collection is now primarily updated by the CancerAnalysisScreenForm.

    setState(() => _sending = false);

    // Scroll to bottom after a short delay to allow list update
    await Future.delayed(const Duration(milliseconds: 100));
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  String _mockPredict(String input) {
    final lower = input.toLowerCase();
    if (lower.contains('lump') || lower.contains('mass') || lower.contains('risk')) {
      return 'Based on your concern, you may be at moderate risk. This is not a diagnosis. We strongly recommend using our Structured Cancer Analysis tool.';
    }
    if (lower.contains('pain') || lower.contains('discomfort')) {
      return 'For non-specific symptoms, it\'s best to track them. If you suspect a serious condition, please use our Structured Cancer Analysis tool.';
    }
    return 'Your query is general. If you are worried about breast cancer risk, please use our Structured Cancer Analysis tool for a dedicated assessment.';
  }

  // Helper function to navigate to the Analysis Form
  void _startAnalysis(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CancerAnalysisScreenForm(
          onPredictionComplete: () {
            // Once prediction is done, pop the form and take user to the reports
            Navigator.pop(context);
            Navigator.of(context).push(MaterialPageRoute(builder: (context) => const CancerAnalysisReports()));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chatbot')),
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).pushNamed('/login'),
            child: const Text('Please sign in to use the chatbot'),
          ),
        ),
      );
    }

    final stream = _firestore
        .collection('chat_messages')
        .where('uid', isEqualTo: user.uid)
        .orderBy('createdAt', descending: false)
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('Health Assistant Chatbot')),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  // This is where the index error would appear if not fixed
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    final from = (data['from'] ?? 'bot').toString();
                    final text = (data['text'] ?? '').toString();
                    final created = data['createdAt'];

                    DateTime createdAt;
                    if (created is Timestamp) {
                      createdAt = created.toDate();
                    } else if (created is DateTime) {
                      createdAt = created;
                    } else {
                      createdAt = DateTime.now();
                    }

                    final isUser = from == 'user';
                    final isCta = from == 'bot_cta'; // Check for CTA message type
                    final formattedTime = DateFormat.jm().format(createdAt.toLocal());

                    // Start of Message Bubble
                    return Align(
                      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: isCta ? const EdgeInsets.all(12) : const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isUser ? Colors.teal : (isCta ? Colors.blue.shade50 : Colors.grey[200]),
                          borderRadius: BorderRadius.circular(12).copyWith(
                            topLeft: isUser ? const Radius.circular(12) : const Radius.circular(0),
                            topRight: isUser ? const Radius.circular(0) : const Radius.circular(12),
                          ),
                          border: isCta ? Border.all(color: Colors.blue.shade200) : null,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                text,
                                style: TextStyle(
                                  color: isUser ? Colors.white : (isCta ? Colors.black87 : Colors.black),
                                  fontWeight: isCta ? FontWeight.w600 : FontWeight.normal,
                                )
                            ),
                            const SizedBox(height: 8),

                            // CTA BUTTON (Visible only for bot_cta messages)
                            if (isCta)
                              ElevatedButton.icon(
                                onPressed: () => _startAnalysis(context),
                                icon: const Icon(Icons.analytics_outlined),
                                label: const Text('Start Structured Analysis'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                              ),

                            if (!isCta)
                              const SizedBox(height: 6),

                            Text(
                                formattedTime,
                                style: TextStyle(
                                    fontSize: 10,
                                    color: isUser ? Colors.white70 : Colors.black54
                                )
                            ),
                          ],
                        ),
                      ),
                    );
                    // End of Message Bubble
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                          hintText: 'Describe symptoms or ask a question...'),
                    ),
                  ),
                ),
                _sending
                    ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.0),
                  child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
                )
                    : IconButton(
                  icon: const Icon(Icons.send, color: Colors.teal),
                  onPressed: _sendMessage,
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}