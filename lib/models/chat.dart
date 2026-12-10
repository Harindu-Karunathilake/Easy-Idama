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

enum MessageType { text, viewingRequest }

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
  });

  final String id;
  final String senderId;
  final String receiverId;
  final String text;
  final DateTime? sentAt;
  final MessageType type;
  final String? listingId;
  final DateTime? viewingAt;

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
      type: d['type'] == 'viewing_request' ? MessageType.viewingRequest : MessageType.text,
      listingId: d['listingId'] as String?,
      viewingAt: viewing is Timestamp ? viewing.toDate() : null,
    );
  }
}
