import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/message_model.dart';

class ChatService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  ChatService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String _userDocPath() {
    final uid = _auth.currentUser?.uid ?? 'anonymous';
    return 'chats/$uid/messages';
  }

  Stream<List<MessageModel>> messagesStream() {
    return _firestore
        .collection(_userDocPath())
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map((d) => MessageModel.fromDoc(d)).toList());
  }

  Future<void> sendMessage(MessageModel message) async {
    await _firestore.collection(_userDocPath()).add(message.toMap());
  }
}
