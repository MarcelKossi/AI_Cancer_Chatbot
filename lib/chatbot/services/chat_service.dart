import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/message_model.dart';

class ChatService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  ChatService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String? _uid() => _auth.currentUser?.uid;

  /// STREAM messages from the correct backend path:
  /// users/{uid}/messages
  Stream<List<MessageModel>> messagesStream() {
    final uid = _uid();
    if (uid == null) return Stream.value([]);

    return _firestore
        .collection("users")
        .doc(uid)
        .collection("messages")
        .orderBy("timestamp", descending: false)
        .snapshots()
        .map((snap) => snap.docs.map((d) => MessageModel.fromDoc(d)).toList());
  }

  /// SAVE message in the same place backend writes
  Future<void> sendMessage(MessageModel msg) async {
    final uid = _uid();
    if (uid == null) throw Exception("Not logged in");

    await _firestore
        .collection("users")
        .doc(uid)
        .collection("messages")
        .add({
      "content": msg.content,
      "isUser": msg.isUser,
      "timestamp": Timestamp.fromDate(msg.timestamp),
    });
  }
}
