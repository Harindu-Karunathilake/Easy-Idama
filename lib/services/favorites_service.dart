import 'package:cloud_firestore/cloud_firestore.dart';

class FavoritesService {
  FavoritesService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('Users').doc(uid).collection('favorites');

  /// Saved listing ids, newest first.
  Stream<List<String>> watchIds(String uid) =>
      _col(uid).orderBy('createdAt', descending: true).snapshots().map((s) => s.docs.map((d) => d.id).toList());

  Future<void> add(String uid, String listingId) =>
      _col(uid).doc(listingId).set({'listingId': listingId, 'createdAt': FieldValue.serverTimestamp()});

  Future<void> remove(String uid, String listingId) => _col(uid).doc(listingId).delete();
}
