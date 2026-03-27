import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Floating Action Button for chat with unread message badge.
/// Shows avatar icon with optional notification badge.
class ChatFAB extends StatelessWidget {
  final VoidCallback onPressed;
  final bool showBadge;

  const ChatFAB({
    super.key,
    required this.onPressed,
    this.showBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      onPressed: onPressed,
      backgroundColor: Colors.teal,
      elevation: 8,
      tooltip: 'Chat with AI Assistant',
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            color: Colors.white,
            size: 28,
          ),
          if (showBadge)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Text(
                    '•',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Factory constructor that creates a FAB with unread message badge.
  /// Listens to Firestore for unread messages.
  static Widget withBadgeListener({
    required VoidCallback onPressed,
  }) {
    final auth = FirebaseAuth.instance;
    final firestore = FirebaseFirestore.instance;

    return StreamBuilder<int>(
      stream: _unreadMessageCount(firestore, auth),
      builder: (context, snapshot) {
        final hasUnread = (snapshot.data ?? 0) > 0;
        return ChatFAB(
          onPressed: onPressed,
          showBadge: hasUnread,
        );
      },
    );
  }

  /// Stream that counts unread messages for current user.
  static Stream<int> _unreadMessageCount(
    FirebaseFirestore firestore,
    FirebaseAuth auth,
  ) {
    final uid = auth.currentUser?.uid ?? 'anonymous';
    return firestore
        .collection('chats')
        .doc(uid)
        .collection('messages')
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length);
  }
}
