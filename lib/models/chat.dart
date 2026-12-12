import 'package:cloud_firestore/cloud_firestore.dart';

class ChatParticipant {
  const ChatParticipant({required this.uid, required this.name, this.photoUrl});

  final String uid;
  final String name;
  final String? photoUrl;
}

class ChatThread {
  const ChatThread({
    required this.id,
    required this.participants,
    required this.info,
    this.lastMessage = '',
    this.lastMessageAt,
    this.lastSenderId,
    this.unread = const {},
    this.listingId,
    this.listingTitle,
    this.deletedUsers = const {},
  });

  final String id;
  final List<String> participants;
  final Map<String, ChatParticipant> info;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final String? lastSenderId;
  final Map<String, int> unread;
  final String? listingId;
  final String? listingTitle;
  final Set<String> deletedUsers;

  String otherId(String me) =>
      participants.firstWhere((p) => p != me, orElse: () => participants.isEmpty ? '' : participants.first);

  ChatParticipant other(String me) {
    final id = otherId(me);
    return info[id] ?? ChatParticipant(uid: id, name: 'EasyIdama user');
  }

  int unreadFor(String uid) => unread[uid] ?? 0;

  /// One thread per pair of users: `smallerUid_largerUid`.
  static String idFor(String a, String b) {
    final ids = [a, b]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  factory ChatThread.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final participants = (d['participants'] as List?)?.whereType<String>().toList() ?? const [];
    final rawInfo = (d['participantInfo'] as Map?) ?? const {};
    final info = <String, ChatParticipant>{};
    rawInfo.forEach((key, value) {
      if (key is String && value is Map) {
        info[key] = ChatParticipant(
          uid: key,
          name: (value['name'] as String?) ?? 'EasyIdama user',
          photoUrl: value['photoUrl'] as String?,
        );
      }
    });
    final unread = <String, int>{};
    ((d['unread'] as Map?) ?? const {}).forEach((k, v) {
      if (k is String && v is num) unread[k] = v.toInt();
    });
    final deleted = <String>{};
    ((d['deletedUsers'] as Map?) ?? const {}).forEach((k, v) {
      if (k is String && v == true) deleted.add(k);
    });
    final last = d['lastMessageAt'];
    return ChatThread(
      id: doc.id,
      participants: participants,
      info: info,
      lastMessage: (d['lastMessage'] as String?) ?? '',
      lastMessageAt: last is Timestamp ? last.toDate() : null,
      lastSenderId: d['lastSenderId'] as String?,
      unread: unread,
      listingId: d['listingId'] as String?,
      listingTitle: d['listingTitle'] as String?,
      deletedUsers: deleted,
    );
  }
}

enum MessageType { text, viewingRequest, offer, offerReply }

/// What happened to a price offer (from the reply messages that follow it).
enum OfferState { open, accepted, declined, countered }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.text,
    this.sentAt,
    this.type = MessageType.text,
    this.listingId,
    this.viewingAt,
    this.offerAmount,
    this.offerId,
    this.offerAction,
  });

  final String id;
  final String senderId;
  final String receiverId;
  final String text;
  final DateTime? sentAt;
  final MessageType type;
  final String? listingId;
  final DateTime? viewingAt;

  /// Set on offers (and counter-offers).
  final double? offerAmount;

  /// On replies: the offer message answered and 'accepted' or 'declined'.
  final String? offerId;
  final String? offerAction;

  bool get isPending => sentAt == null;

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    // Older messages used "timestamp", which is still the field we write.
    final ts = d['timestamp'];
    final viewing = d['viewingAt'];
    return ChatMessage(
      id: doc.id,
      senderId: (d['senderId'] as String?) ?? '',
      receiverId: (d['receiverId'] as String?) ?? '',
      text: (d['text'] as String?) ?? (d['message'] as String?) ?? '',
      sentAt: ts is Timestamp ? ts.toDate() : null,
      type: switch (d['type']) {
        'viewing_request' => MessageType.viewingRequest,
        'offer' => MessageType.offer,
        'offer_reply' => MessageType.offerReply,
        _ => MessageType.text,
      },
      offerAmount: (d['offerAmount'] as num?)?.toDouble(),
      offerId: d['offerId'] as String?,
      offerAction: d['offerAction'] as String?,
      listingId: d['listingId'] as String?,
      viewingAt: viewing is Timestamp ? viewing.toDate() : null,
    );
  }
}

/// Works out each offer's state from the newest-first message list: a reply
/// accepts or declines it, and a later offer from the other side counters it.
Map<String, OfferState> offerStates(List<ChatMessage> newestFirst) {
  final states = <String, OfferState>{};
  final replies = <String, String>{};
  for (final m in newestFirst) {
    if (m.type == MessageType.offerReply && m.offerId != null) replies[m.offerId!] ??= m.offerAction ?? '';
  }
  String? laterOfferBy;
  for (final m in newestFirst) {
    if (m.type != MessageType.offer) continue;
    final reply = replies[m.id];
    states[m.id] = reply == 'accepted'
        ? OfferState.accepted
        : reply == 'declined'
        ? OfferState.declined
        : laterOfferBy != null && laterOfferBy != m.senderId
        ? OfferState.countered
        : OfferState.open;
    laterOfferBy ??= m.senderId;
  }
  return states;
}

/// Words that often come with advance-payment scams, in English, Sinhala
/// and Tamil. Messages from the other person that use them get a warning.
const _scamWords = [
  'advance', 'deposit', 'pay first', 'bank transfer', 'transfer the money', 'western union', 'ez cash',
  'ezcash', 'mcash', 'gift card', 'crypto', 'booking fee', 'reservation fee', 'token money',
  'අත්තිකාරම්', 'තැන්පතු', 'මුදල් යවන්න', 'முன்பணம்', 'வைப்புத்தொகை', 'பணம் அனுப்ப',
];

bool looksLikeAdvancePayment(String text) {
  final t = text.toLowerCase();
  return _scamWords.any(t.contains);
}
