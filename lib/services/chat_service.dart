import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/formatters.dart';
import '../models/chat.dart';

class ChatService {
  ChatService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _chats => _db.collection('chats');

  Stream<List<ChatThread>> watchThreads(String uid) => _chats
      .where('participants', arrayContains: uid)
      .orderBy('lastMessageAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(ChatThread.fromDoc).toList());

  Stream<int> watchUnreadTotal(String uid) => watchThreads(uid)
      .map((threads) => threads.fold<int>(0, (total, t) => total + t.unreadFor(uid)));

  Stream<ChatThread?> watchThread(String chatId) =>
      _chats.doc(chatId).snapshots().map((s) => s.exists ? ChatThread.fromDoc(s) : null);

  /// Newest first (the chat list is drawn bottom-up).
  Stream<List<ChatMessage>> watchMessages(String chatId) => _chats
      .doc(chatId)
      .collection('messages')
      .orderBy('timestamp', descending: true)
      .limit(300)
      .snapshots()
      .map((s) => s.docs.map(ChatMessage.fromDoc).toList());

  /// Sends a message, creating the thread on first contact.
  Future<void> send({
    required ChatParticipant me,
    required ChatParticipant other,
    required String text,
    String? listingId,
    String? listingTitle,
    DateTime? viewingAt,
    double? offerAmount,
    String? offerId,
    String? offerAction,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final chatId = ChatThread.idFor(me.uid, other.uid);
    final chatRef = _chats.doc(chatId);
    final messageRef = chatRef.collection('messages').doc();
    final participants = [me.uid, other.uid]..sort();

    final preview = viewingAt != null
        ? '📅 Viewing request · ${Fmt.dateTime(viewingAt)}'
        : offerAmount != null
        ? '💰 Offer · ${Fmt.price(offerAmount)}'
        : trimmed;
    final type = viewingAt != null
        ? 'viewing_request'
        : offerAmount != null
        ? 'offer'
        : offerId != null
        ? 'offer_reply'
        : 'text';

    final batch = _db.batch();
    batch.set(
      chatRef,
      {
        'participants': participants,
        'participantInfo': {
          me.uid: {'name': me.name, 'photoUrl': me.photoUrl},
          // Only overwrite the other person's details when we actually have them.
          if (other.name.isNotEmpty && other.name != 'EasyIdama user')
            other.uid: {'name': other.name, 'photoUrl': other.photoUrl},
        },
        'lastMessage': preview.length > 140 ? '${preview.substring(0, 139)}…' : preview,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastSenderId': me.uid,
        'unread': {other.uid: FieldValue.increment(1)},
        'listingId': ?listingId,
        'listingTitle': ?listingTitle,
      },
      SetOptions(merge: true),
    );
    batch.set(messageRef, {
      'senderId': me.uid,
      'receiverId': other.uid,
      'text': trimmed,
      'timestamp': FieldValue.serverTimestamp(),
      'type': type,
      'listingId': ?listingId,
      'offerAmount': ?offerAmount,
      'offerId': ?offerId,
      'offerAction': ?offerAction,
      if (viewingAt != null) 'viewingAt': Timestamp.fromDate(viewingAt),
    });
    await batch.commit();
  }

  Future<void> markRead(String chatId, String uid) async {
    try {
      await _chats.doc(chatId).update({'unread.$uid': 0});
    } catch (_) {
      // The thread may not exist yet; nothing to mark.
    }
  }
}
