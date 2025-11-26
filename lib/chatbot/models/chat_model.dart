// lib/chatbot/models/chat_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class ChatModel {
  final String id;
  final String title;
  final DateTime createdAt;

  ChatModel({
    required this.id,
    required this.title,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'title': title,
    'createdAt': Timestamp.fromDate(createdAt),
  };

  factory ChatModel.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    Timestamp? ts;
    if (data['createdAt'] != null && data['createdAt'] is Timestamp) {
      ts = data['createdAt'] as Timestamp;
    }
    final createdAt = ts?.toDate() ?? DateTime.now();

    return ChatModel(
      id: doc.id,
      title: data['title'] ?? '',
      createdAt: createdAt,
    );
  }
}
