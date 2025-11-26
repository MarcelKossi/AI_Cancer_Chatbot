// lib/chatbot/services/chat_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/message_model.dart';
import '../models/chat_model.dart';

class ChatService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  ChatService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String? _uid() => _auth.currentUser?.uid;

  DocumentReference _userDocRef() {
    final uid = _uid();
    if (uid == null) {
      throw Exception('Not logged in');
    }
    return _firestore.collection('users').doc(uid);
  }

  CollectionReference _chatsCollection() => _userDocRef().collection('chats');

  CollectionReference _messagesCollection(String chatId) =>
      _chatsCollection().doc(chatId).collection('messages');

  /// Stream list of chats for the current user (ordered by createdAt desc)
  Stream<List<ChatModel>> chatsStream() {
    try {
      return _chatsCollection()
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snap) => snap.docs.map((d) => ChatModel.fromDoc(d)).toList());
    } catch (e) {
      // If not logged in, return empty stream
      return Stream.value([]);
    }
  }

  /// Create a new chat with an auto-generated title "Chat N"
  Future<ChatModel> createNewChatAutoTitle() async {
    final uid = _uid();
    if (uid == null) throw Exception('Not logged in');

    // Count existing chats to pick next number
    final snapshot = await _chatsCollection().get();
    final nextNumber = snapshot.docs.length + 1;
    final title = 'Chat $nextNumber';

    final docRef = await _chatsCollection().add({
      'title': title,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });

    final doc = await docRef.get();
    return ChatModel.fromDoc(doc);
  }

  /// Create chat with provided title
  Future<ChatModel> createChatWithTitle(String title) async {
    final uid = _uid();
    if (uid == null) throw Exception('Not logged in');

    final docRef = await _chatsCollection().add({
      'title': title,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });

    final doc = await docRef.get();
    return ChatModel.fromDoc(doc);
  }

  /// Delete a chat and all its messages
  Future<void> deleteChat(String chatId) async {
    final uid = _uid();
    if (uid == null) throw Exception('Not logged in');

    final messagesRef = _messagesCollection(chatId);
    // Batch delete messages (safe approach: paginate if many messages)
    final batch = _firestore.batch();

    final messagesSnap = await messagesRef.get();
    for (final doc in messagesSnap.docs) {
      batch.delete(doc.reference);
    }
    // Delete chat doc itself
    final chatDocRef = _chatsCollection().doc(chatId);
    batch.delete(chatDocRef);

    await batch.commit();
  }

  /// Stream messages for a specific chatId
  Stream<List<MessageModel>> messagesStream(String chatId) {
    final uid = _uid();
    if (uid == null) return Stream.value([]);

    return _messagesCollection(chatId)
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map((d) => MessageModel.fromDoc(d)).toList());
  }

  /// Send a message inside a chat
  Future<void> sendMessage(String chatId, MessageModel msg) async {
    final uid = _uid();
    if (uid == null) throw Exception('Not logged in');

    await _messagesCollection(chatId).add(msg.toMap());

    // Optionally update lastActivity or lastMessage metadata on chat doc:
    await _chatsCollection().doc(chatId).update({
      'lastMessage': msg.content,
      'lastActivity': Timestamp.fromDate(msg.timestamp),
    }).catchError((_) {
      // ignore if update fails (maybe older chat docs don't have fields)
    });
  }

  /// Helper to get a reference to a chat doc (if needed)
  DocumentReference chatDocRef(String chatId) =>
      _chatsCollection().doc(chatId);
}
