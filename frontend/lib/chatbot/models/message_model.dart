import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  final String id;
  final String content;
  final bool isUser;
  final DateTime timestamp;
  final String userId; // CRITICAL FIX: Added the userId field

  MessageModel({
    required this.id,
    required this.content,
    required this.isUser,
    required this.timestamp,
    required this.userId, // CRITICAL FIX: Added to constructor
  });

  // CRITICAL FIX: `toMap` now includes the userId for saving to Firestore
  Map<String, dynamic> toMap() => {
        'content': content,
        'isUser': isUser,
        'timestamp': Timestamp.fromDate(timestamp),
        'userId': userId, 
      };

  // CRITICAL FIX: `fromDoc` now reads the userId from the document
  factory MessageModel.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    
    Timestamp? timestamp = data['timestamp'] as Timestamp?;
    final dateTime = timestamp?.toDate() ?? DateTime.now();
    
    return MessageModel(
      id: doc.id,
      content: data['content'] as String? ?? '',
      isUser: data['isUser'] as bool? ?? false,
      timestamp: dateTime,
      userId: data['userId'] as String? ?? '', // Read userId here
    );
  }
}
