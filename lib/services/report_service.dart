import 'package:cloud_firestore/cloud_firestore.dart';

/// Reporting and blocking (required by Google Play for user-generated content).
class ReportService {
  ReportService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Future<void> reportListing({
    required String reporterId,
    required String listingId,
    required String ownerId,
    required String reason,
    String details = '',
  }) {
    return _db.collection('reports').add({
      'type': 'listing',
      'reporterId': reporterId,
      'listingId': listingId,
      'targetUserId': ownerId,
      'reason': details.trim().isEmpty ? reason : '$reason: ${details.trim()}',
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> reportUser({
    required String reporterId,
    required String userId,
    required String reason,
    String? chatId,
  }) {
    return _db.collection('reports').add({
      'type': 'user',
      'reporterId': reporterId,
      'targetUserId': userId,
      'chatId': ?chatId,
      'reason': reason,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  DocumentReference<Map<String, dynamic>> _block(String uid, String other) =>
      _db.collection('Users').doc(uid).collection('blocked').doc(other);

  Stream<bool> watchBlocked(String uid, String other) =>
      _block(uid, other).snapshots().map((s) => s.exists);

  Future<void> block(String uid, String other) =>
      _block(uid, other).set({'createdAt': FieldValue.serverTimestamp()});

  Future<void> unblock(String uid, String other) => _block(uid, other).delete();
}
