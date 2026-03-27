import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/message_model.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<List<MessageModel>> messagesStream() {
    final uid = _auth.currentUser?.uid;

    // If the user is not logged in, return an empty stream to avoid errors.
    if (uid == null) {
      return Stream.value([]);
    }

    // This query now matches the secure rules.
    return _firestore
        .collection('chat_messages') // 1. Query the correct flat collection.
        .where('userId', isEqualTo: uid) // 2. Filter for the current user's messages.
        .orderBy('timestamp', descending: false) // 3. Order messages by time.
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => MessageModel.fromDoc(doc)).toList());
  }

  Future<void> sendMessage(MessageModel message) async {
    // The security rules will automatically ensure that the 'userId' in the message
    // matches the authenticated user, so this write will be allowed.
    await _firestore
        .collection('chat_messages') // Save to the correct flat collection.
        .add(message.toMap());
  }
}
