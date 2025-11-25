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
    final data = doc.data() as Map<String, dynamic>;

    // Handle both 'timestamp' and 'createdAt' fields for backward compatibility
    Timestamp? timestamp;
    if (data['timestamp'] != null) {
      timestamp = data['timestamp'] as Timestamp;
    } else if (data['createdAt'] != null) {
      timestamp = data['createdAt'] as Timestamp;
    }

    // Default to current time if neither field exists
    final dateTime = timestamp?.toDate() ?? DateTime.now();

    return MessageModel(
      id: doc.id,
      content: data['content'] ?? '',
      isUser: data['isUser'] ?? false,
      timestamp: dateTime,
    );
  }
}
