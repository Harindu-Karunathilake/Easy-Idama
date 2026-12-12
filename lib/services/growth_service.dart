import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/listing.dart';
import 'analytics.dart';
import '../models/listing_filter.dart';
import '../models/professional.dart';
import '../models/public_profile.dart';
import '../models/saved_search.dart';

/// Saved searches (with alerts), seller profiles and reviews, listing stats
/// and the professionals directory.
class GrowthService {
  GrowthService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  // ------------------------------------------------------------ saved searches

  CollectionReference<Map<String, dynamic>> _searches(String uid) =>
      _db.collection('Users').doc(uid).collection('savedSearches');

  Stream<List<SavedSearch>> watchSavedSearches(String uid) =>
      _searches(uid)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((s) => s.docs.map(SavedSearch.fromDoc).toList());

  Future<void> saveSearch(String uid, {required String name, required ListingFilter filter, bool alerts = true}) =>
      _searches(uid).add({
        'name': name.trim().isEmpty ? filter.summary : name.trim(),
        'filter': filter.toMap(),
        'alerts': alerts,
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> setSearchAlerts(String uid, SavedSearch s, bool alerts) =>
      _searches(uid)
          .doc(s.id)
          .set({'name': s.name, 'filter': s.filter.toMap(), 'alerts': alerts}, SetOptions(merge: true));

  Future<void> deleteSearch(String uid, String id) => _searches(uid).doc(id).delete();

  // ------------------------------------------------------------ seller profiles

  Stream<PublicProfile?> watchProfile(String uid) =>
      _db.collection('PublicProfiles').doc(uid).snapshots().map((s) => s.exists ? PublicProfile.fromDoc(s) : null);

  Future<List<Listing>> sellerListings(String uid) async {
    final snap = await _db
        .collection('Listings')
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: 'approved')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    return snap.docs.map(Listing.fromDoc).toList();
  }

  CollectionReference<Map<String, dynamic>> _reviews(String sellerUid) =>
      _db.collection('PublicProfiles').doc(sellerUid).collection('reviews');

  Stream<List<Review>> watchReviews(String sellerUid) =>
      _reviews(sellerUid)
          .orderBy('updatedAt', descending: true)
          .limit(50)
          .snapshots()
          .map((s) => s.docs.map(Review.fromDoc).toList());

  /// Allowed only after chatting with the seller (see firestore.rules).
  Future<void> saveReview({
    required String sellerUid,
    required String reviewerUid,
    required String reviewerName,
    String? reviewerPhotoUrl,
    required int rating,
    required String text,
  }) => _reviews(sellerUid).doc(reviewerUid).set({
    'reviewerId': reviewerUid,
    'reviewerName': reviewerName,
    'reviewerPhotoUrl': reviewerPhotoUrl,
    'rating': rating,
    'text': text.trim(),
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> deleteReview(String sellerUid, String reviewerUid) => _reviews(sellerUid).doc(reviewerUid).delete();

  // ------------------------------------------------------------ listing stats

  static final _viewed = <String>{};

  /// Counts one view per listing per app session. Never throws.
  Future<void> recordView(Listing listing, {String? viewerUid}) async {
    if (viewerUid == listing.ownerId || !_viewed.add(listing.id) || !listing.isLive) return;
    Analytics.viewListing(listing.id, listing.category, listing.district);
    try {
      await _db.collection('listingStats').doc(listing.id).set({
        'views': FieldValue.increment(1),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Stream<ListingStats> watchStats(String listingId) =>
      _db.collection('listingStats').doc(listingId).snapshots().map((s) => ListingStats.fromMap(s.data()));

  // ------------------------------------------------------------ professionals

  CollectionReference<Map<String, dynamic>> get _pros => _db.collection('professionals');

  Future<List<Professional>> professionals() async {
    final snap = await _pros.where('active', isEqualTo: true).orderBy('name').limit(500).get();
    return snap.docs.map(Professional.fromDoc).toList();
  }

  Stream<List<Professional>> watchAllProfessionals() =>
      _pros.orderBy('name').limit(500).snapshots().map((s) => s.docs.map(Professional.fromDoc).toList());

  Future<void> saveProfessional(Professional p) async {
    final data = {...p.toMap(), 'updatedAt': FieldValue.serverTimestamp()};
    if (p.id.isEmpty) {
      await _pros.add({...data, 'createdAt': FieldValue.serverTimestamp()});
    } else {
      await _pros.doc(p.id).set(data, SetOptions(merge: true));
    }
  }

  Future<void> deleteProfessional(String id) => _pros.doc(id).delete();
}
