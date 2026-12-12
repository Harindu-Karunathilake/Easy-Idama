import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import '../config/app_config.dart';
import '../core/errors.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';
import 'storage_paths.dart';

/// A file chosen for a deed or survey plan.
class PickedDocument {
  const PickedDocument({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

/// Storage paths of a listing's private documents.
class ListingDocuments {
  const ListingDocuments({this.deedPath, this.deedName, this.planPath, this.planName});

  final String? deedPath;
  final String? deedName;
  final String? planPath;
  final String? planName;

  bool get hasDeed => deedPath != null;
  bool get hasPlan => planPath != null;
}

class ListingPage {
  const ListingPage(this.items, this.cursor, this.hasMore);
  final List<Listing> items;
  final DocumentSnapshot<Map<String, dynamic>>? cursor;
  final bool hasMore;
}

class ListingService {
  ListingService({FirebaseFirestore? db, FirebaseStorage? storage})
    : _db = db ?? FirebaseFirestore.instance,
      _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('Listings');

  Query<Map<String, dynamic>> get _live => _col.where('status', isEqualTo: 'approved');

  // ---------------------------------------------------------------- reading

  Future<ListingPage> fetchLatest({
    DocumentSnapshot<Map<String, dynamic>>? after,
    int limit = AppConfig.pageSize,
  }) async {
    var q = _live.orderBy('createdAt', descending: true).limit(limit);
    if (after != null) q = q.startAfterDocument(after);
    final snap = await q.get();
    return ListingPage(
      snap.docs.map(Listing.fromDoc).toList(),
      snap.docs.isEmpty ? after : snap.docs.last,
      snap.docs.length == limit,
    );
  }

  /// Admin-featured and paid (boosted) listings; boosted ones first.
  Future<List<Listing>> fetchFeatured() async {
    final snap = await _live.where('featured', isEqualTo: true).orderBy('createdAt', descending: true).limit(20).get();
    final list = snap.docs.map(Listing.fromDoc).toList();
    list.sort((a, b) => (b.isBoosted ? 1 : 0).compareTo(a.isBoosted ? 1 : 0));
    return list;
  }

  /// Category and district are filtered by Firestore; the rest in the app.
  Future<List<Listing>> search(ListingFilter filter) async {
    Query<Map<String, dynamic>> q = _live;
    if (filter.category != null) q = q.where('category', isEqualTo: filter.category);
    if (filter.district != null) q = q.where('district', isEqualTo: filter.district);
    final snap = await q.orderBy('createdAt', descending: true).limit(AppConfig.searchScanLimit).get();
    return filter.apply(snap.docs.map(Listing.fromDoc));
  }

  /// Recent live listings matching the user's onboarding interests. A single
  /// type or district is filtered by Firestore; several are filtered here
  /// (whereIn on two fields would need extra indexes).
  Future<List<Listing>> recommended({
    required Set<String> categories,
    required Set<String> districts,
    int limit = 10,
  }) async {
    Query<Map<String, dynamic>> q = _live;
    if (categories.length == 1) q = q.where('category', isEqualTo: categories.first);
    if (districts.length == 1) q = q.where('district', isEqualTo: districts.first);
    final snap = await q.orderBy('createdAt', descending: true).limit(100).get();
    return snap.docs
        .map(Listing.fromDoc)
        .where(
          (l) =>
              (categories.isEmpty || categories.contains(l.category)) &&
              (districts.isEmpty || districts.contains(l.district)),
        )
        .take(limit)
        .toList();
  }

  Future<List<Listing>> fetchWithLocation() async {
    final snap = await _live.orderBy('createdAt', descending: true).limit(AppConfig.searchScanLimit).get();
    return snap.docs.map(Listing.fromDoc).where((l) => l.hasLocation).toList();
  }

  /// Live listings of the same type in the same district, for the area price
  /// comparison on a listing page.
  Future<List<Listing>> comparables(Listing listing) async {
    if (listing.district.isEmpty) return const [];
    final snap = await _live
        .where('category', isEqualTo: listing.category)
        .where('district', isEqualTo: listing.district)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .get();
    return snap.docs.map(Listing.fromDoc).toList();
  }

  Future<List<Listing>> similarTo(Listing listing) async {
    final snap = await _live
        .where('district', isEqualTo: listing.district)
        .orderBy('createdAt', descending: true)
        .limit(8)
        .get();
    return snap.docs.map(Listing.fromDoc).where((l) => l.id != listing.id).take(6).toList();
  }

  Stream<Listing?> watch(String id) => _col.doc(id).snapshots().map((s) => s.exists ? Listing.fromDoc(s) : null);

  Future<Listing?> get(String id) async {
    final snap = await _col.doc(id).get();
    return snap.exists ? Listing.fromDoc(snap) : null;
  }

  /// Loads listings by id, skipping any that were deleted or hidden.
  Future<List<Listing>> getMany(Iterable<String> ids) async {
    final results = await Future.wait(
      ids.map((id) async {
        try {
          return await get(id);
        } catch (_) {
          return null;
        }
      }),
    );
    return results.whereType<Listing>().toList();
  }

  Stream<List<Listing>> watchMine(String uid) => _col
      .where('userId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Listing.fromDoc).toList());

  Future<ListingDocuments> getDocuments(String listingId) async {
    final snap = await _col.doc(listingId).collection('private').doc('documents').get();
    final d = snap.data();
    if (d == null) return const ListingDocuments();
    return ListingDocuments(
      deedPath: d['deedPath'] as String?,
      deedName: d['deedName'] as String?,
      planPath: d['planPath'] as String?,
      planName: d['planName'] as String?,
    );
  }

  /// Short-lived link to view a private document (owner or admin only).
  Future<String> documentUrl(String path) => _storage.ref(path).getDownloadURL();

  // ---------------------------------------------------------------- writing

  String newId() => _col.doc().id;

  /// Creates a listing in "pending" state for admin review. Photos and
  /// documents are uploaded first; if saving fails they are removed again.
  Future<void> create({
    required String id,
    required String uid,
    required Listing draft,
    required List<XFile> photos,
    PickedDocument? deed,
    PickedDocument? plan,
    void Function(String step)? onProgress,
  }) async {
    if (photos.isEmpty) throw const UserMessage('Add at least one photo.');
    final uploaded = <Reference>[];
    try {
      final urls = await _uploadPhotos(uid, id, photos, uploaded, onProgress);
      final docs = await _uploadDocuments(uid, id, deed, plan, uploaded, onProgress);

      onProgress?.call('Saving your listing…');
      final batch = _db.batch();
      batch.set(_col.doc(id), {
        ...draft.copyWith(imageUrls: urls).toEditableMap(),
        'userId': uid,
        'status': 'pending',
        'verificationStatus': 'none',
        'verified': false,
        'featured': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (docs.isNotEmpty) {
        batch.set(_col.doc(id).collection('private').doc('documents'), {
          ...docs,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    } catch (e) {
      for (final ref in uploaded) {
        ref.delete().ignore();
      }
      rethrow;
    }
  }

  /// Saves edits. Any change sends the listing back to review.
  Future<void> update({
    required Listing original,
    required Listing edited,
    required List<String> keptPhotoUrls,
    required List<XFile> newPhotos,
    PickedDocument? deed,
    PickedDocument? plan,
    void Function(String step)? onProgress,
  }) async {
    if (keptPhotoUrls.isEmpty && newPhotos.isEmpty) {
      throw const UserMessage('Add at least one photo.');
    }
    final uid = original.ownerId;
    final uploaded = <Reference>[];
    try {
      final newUrls = await _uploadPhotos(uid, original.id, newPhotos, uploaded, onProgress);
      final docs = await _uploadDocuments(uid, original.id, deed, plan, uploaded, onProgress);

      onProgress?.call('Saving changes…');
      final batch = _db.batch();
      batch.update(_col.doc(original.id), {
        ...edited.copyWith(imageUrls: [...keptPhotoUrls, ...newUrls]).toEditableMap(),
        'status': 'pending',
        'rejectionReason': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (docs.isNotEmpty) {
        batch.set(_col.doc(original.id).collection('private').doc('documents'), {
          ...docs,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      await batch.commit();
    } catch (e) {
      for (final ref in uploaded) {
        ref.delete().ignore();
      }
      rethrow;
    }

    // Remove photos the seller took out.
    for (final url in original.imageUrls.where((u) => !keptPhotoUrls.contains(u))) {
      try {
        await _storage.refFromURL(url).delete();
      } catch (_) {}
    }
  }

  Future<void> markSold(String id) => _col.doc(id).update({
    'status': 'sold',
    'soldAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  /// Files are removed by the onListingDeleted Cloud Function.
  Future<void> delete(String id) => _col.doc(id).delete();

  /// Plots of a live subdivided block that are sold (stays live).
  Future<void> setSoldPlots(String id, List<String> labels) =>
      _col.doc(id).update({'soldPlots': labels, 'updatedAt': FieldValue.serverTimestamp()});

  /// Marks several live listings as sold (bulk action in My listings).
  Future<void> markSoldMany(Iterable<String> ids) async {
    final batch = _db.batch();
    for (final id in ids) {
      batch.update(_col.doc(id), {
        'status': 'sold',
        'soldAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<void> deleteMany(Iterable<String> ids) async {
    final batch = _db.batch();
    for (final id in ids) {
      batch.delete(_col.doc(id));
    }
    await batch.commit();
  }

  Future<List<String>> _uploadPhotos(
    String uid,
    String listingId,
    List<XFile> photos,
    List<Reference> uploaded,
    void Function(String step)? onProgress,
  ) async {
    final urls = <String>[];
    for (var i = 0; i < photos.length; i++) {
      onProgress?.call('Uploading photo ${i + 1} of ${photos.length}…');
      final photo = photos[i];
      final ext = StoragePaths.extensionOf(photo.name);
      final name = 'photo_${DateTime.now().millisecondsSinceEpoch}_$i.$ext';
      final ref = _storage.ref(StoragePaths.listingPhoto(uid, listingId, name));
      await ref.putFile(
        File(photo.path),
        SettableMetadata(contentType: StoragePaths.contentTypeFor(photo.name), cacheControl: 'public, max-age=604800'),
      );
      uploaded.add(ref);
      urls.add(await ref.getDownloadURL());
    }
    return urls;
  }

  Future<Map<String, dynamic>> _uploadDocuments(
    String uid,
    String listingId,
    PickedDocument? deed,
    PickedDocument? plan,
    List<Reference> uploaded,
    void Function(String step)? onProgress,
  ) async {
    final result = <String, dynamic>{};
    Future<void> upload(String kind, PickedDocument doc) async {
      if (doc.bytes.lengthInBytes > 20 * 1024 * 1024) {
        throw UserMessage('The $kind file is larger than 20 MB.');
      }
      onProgress?.call('Uploading $kind…');
      final ext = StoragePaths.extensionOf(doc.name, fallback: 'pdf');
      final path = StoragePaths.privateDocument(
        uid,
        listingId,
        '${kind}_${DateTime.now().millisecondsSinceEpoch}.$ext',
      );
      final ref = _storage.ref(path);
      await ref.putData(doc.bytes, SettableMetadata(contentType: StoragePaths.contentTypeFor(doc.name)));
      uploaded.add(ref);
      result['${kind}Path'] = path;
      result['${kind}Name'] = doc.name;
    }

    if (deed != null) await upload('deed', deed);
    if (plan != null) await upload('plan', plan);
    return result;
  }

  // ---------------------------------------------------------------- admin

  Stream<List<Listing>> watchByStatus(String status) => _col
      .where('status', isEqualTo: status)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(Listing.fromDoc).toList());

  Stream<List<Listing>> watchVerificationQueue() => _col
      .where('verificationStatus', isEqualTo: 'pending_review')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(Listing.fromDoc).toList());

  /// Every listing, including ones from the first app version that have no
  /// status or createdAt yet (so no orderBy here).
  Future<List<Listing>> fetchAllForAdmin() async {
    final snap = await _col.limit(500).get();
    final list = snap.docs.map(Listing.fromDoc).toList();
    list.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    return list;
  }

  Future<void> approve(String id, String adminUid) => _col.doc(id).update({
    'status': 'approved',
    'rejectionReason': FieldValue.delete(),
    'reviewedBy': adminUid,
    'reviewedAt': FieldValue.serverTimestamp(),
    // Listings from the first app version had no createdAt.
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> reject(String id, String adminUid, String reason) => _col.doc(id).update({
    'status': 'rejected',
    'rejectionReason': reason,
    'reviewedBy': adminUid,
    'reviewedAt': FieldValue.serverTimestamp(),
  });

  Future<void> setFeatured(String id, bool featured) => _col.doc(id).update({'featured': featured});

  Future<void> grantVerification(String id, String adminUid) => _col.doc(id).update({
    'verificationStatus': 'verified',
    'verified': true,
    'verificationNote': FieldValue.delete(),
    'verifiedBy': adminUid,
    'verifiedAt': FieldValue.serverTimestamp(),
  });

  Future<void> rejectVerification(String id, String adminUid, String note) => _col.doc(id).update({
    'verificationStatus': 'rejected',
    'verified': false,
    'verificationNote': note,
    'verifiedBy': adminUid,
    'verifiedAt': FieldValue.serverTimestamp(),
  });

  /// Gives first-version listings the fields the new app relies on.
  Future<void> backfillLegacy(Listing l) async {
    final snap = await _col.doc(l.id).get();
    final d = snap.data() ?? {};
    final updates = <String, dynamic>{};
    if (d['createdAt'] == null) updates['createdAt'] = FieldValue.serverTimestamp();
    if (d['status'] == null) updates['status'] = 'pending';
    if (d['verificationStatus'] == null) updates['verificationStatus'] = 'none';
    if (d['verified'] == null) updates['verified'] = false;
    if (d['featured'] == null) updates['featured'] = false;
    if (d['price'] is String) updates['price'] = l.price;
    if (d['category'] != l.category) updates['category'] = l.category;
    if (updates.isNotEmpty) await _col.doc(l.id).update(updates);
  }
}
