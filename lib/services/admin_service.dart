import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../config/app_config.dart';
import '../models/app_user.dart';

class AdminStats {
  const AdminStats({
    this.users = 0,
    this.liveListings = 0,
    this.pendingListings = 0,
    this.pendingVerifications = 0,
    this.openReports = 0,
    this.soldListings = 0,
  });

  final int users;
  final int liveListings;
  final int pendingListings;
  final int pendingVerifications;
  final int openReports;
  final int soldListings;
}

class Report {
  const Report({
    required this.id,
    required this.type,
    required this.reason,
    required this.reporterId,
    this.listingId,
    this.targetUserId,
    this.createdAt,
  });

  final String id;
  final String type;
  final String reason;
  final String reporterId;
  final String? listingId;
  final String? targetUserId;
  final DateTime? createdAt;

  factory Report.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final created = d['createdAt'];
    return Report(
      id: doc.id,
      type: (d['type'] as String?) ?? 'listing',
      reason: (d['reason'] as String?) ?? '',
      reporterId: (d['reporterId'] as String?) ?? '',
      listingId: d['listingId'] as String?,
      targetUserId: d['targetUserId'] as String?,
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}

class AdminService {
  AdminService({FirebaseFirestore? db, FirebaseFunctions? functions})
    : _db = db ?? FirebaseFirestore.instance,
      _functions = functions ?? FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  Future<int> _count(Query<Map<String, dynamic>> q) async {
    final snap = await q.count().get();
    return snap.count ?? 0;
  }

  Future<AdminStats> stats() async {
    final listings = _db.collection('Listings');
    final results = await Future.wait([
      _count(_db.collection('Users')),
      _count(listings.where('status', isEqualTo: 'approved')),
      _count(listings.where('status', isEqualTo: 'pending')),
      _count(listings.where('verificationStatus', isEqualTo: 'pending_review')),
      _count(_db.collection('reports').where('status', isEqualTo: 'open')),
      _count(listings.where('status', isEqualTo: 'sold')),
    ]);
    return AdminStats(
      users: results[0],
      liveListings: results[1],
      pendingListings: results[2],
      pendingVerifications: results[3],
      openReports: results[4],
      soldListings: results[5],
    );
  }

  /// Every user (no orderBy, so profiles without createdAt are included).
  Future<List<AppUser>> fetchUsers() async {
    final snap = await _db.collection('Users').limit(1000).get();
    final users = snap.docs.map(AppUser.fromDoc).toList();
    users.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return users;
  }

  Future<void> setRole(String uid, String role) =>
      _functions.httpsCallable('adminSetUserRole').call<dynamic>({'uid': uid, 'role': role});

  Future<void> setStatus(String uid, String status) =>
      _functions.httpsCallable('adminSetUserStatus').call<dynamic>({'uid': uid, 'status': status});

  Future<void> deleteUser(String uid) => _functions.httpsCallable('adminDeleteUser').call<dynamic>({'uid': uid});

  Stream<List<Report>> watchOpenReports() => _db
      .collection('reports')
      .where('status', isEqualTo: 'open')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(Report.fromDoc).toList());

  Future<void> resolveReport(String id, String adminUid, String resolution) =>
      _db.collection('reports').doc(id).update({
        'status': 'resolved',
        'resolution': resolution,
        'resolvedBy': adminUid,
        'resolvedAt': FieldValue.serverTimestamp(),
      });

  Future<int> verificationFee() async {
    final snap = await _db.collection('config').doc('public').get();
    final fee = snap.data()?['verificationFeeLkr'];
    return fee is num ? fee.round() : AppConfig.defaultVerificationFeeLkr;
  }

  Future<void> setVerificationFee(int fee) =>
      _db.collection('config').doc('public').set({'verificationFeeLkr': fee}, SetOptions(merge: true));

  /// Boost prices as {days: priceLkr}. The whole map is replaced on save, so
  /// removed plans disappear (functions/src/growth.js boostPlans()).
  Future<void> setBoostPlans(Map<int, int> plans) => _db.collection('config').doc('public').update({
    'boostPlans': {for (final e in plans.entries) '${e.key}': e.value},
  });

  /// Document check fee and boost credit packs ({credits: priceLkr}).
  Future<void> setPaidExtras({required int deedCheckFee, required Map<int, int> creditPacks}) =>
      _db.collection('config').doc('public').update({
        'deedCheckFeeLkr': deedCheckFee,
        'creditPacks': [
          for (final e in creditPacks.entries) {'credits': e.key, 'priceLkr': e.value},
        ],
      });

  Future<int> minSupportedBuild() async {
    final snap = await _db.collection('config').doc('public').get();
    final v = snap.data()?['minSupportedBuild'];
    return v is num ? v.toInt() : 0;
  }

  Future<void> setMinSupportedBuild(int build) =>
      _db.collection('config').doc('public').set({'minSupportedBuild': build}, SetOptions(merge: true));
}
