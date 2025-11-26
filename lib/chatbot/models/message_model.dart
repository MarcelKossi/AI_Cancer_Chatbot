// lib/chatbot/models/message_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  final String id;
  final String content;
  final bool isUser;
  final DateTime timestamp;

  MessageModel({
    required this.id,
    required this.content,
    required this.isUser,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() => {
    'content': content,
    'isUser': isUser,
    'timestamp': Timestamp.fromDate(timestamp),
  };

  factory MessageModel.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    // Support both timestamp and createdAt for backwards compatibility:
    Timestamp? ts;
    if (data['timestamp'] != null && data['timestamp'] is Timestamp) {
      ts = data['timestamp'] as Timestamp;
    } else if (data['createdAt'] != null && data['createdAt'] is Timestamp) {
      ts = data['createdAt'] as Timestamp;
    }

    final dateTime = ts?.toDate() ?? DateTime.now();

    return MessageModel(
      id: doc.id,
      content: data['content'] ?? '',
      isUser: data['isUser'] ?? false,
      timestamp: dateTime,
    );
  }
}
