import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../config/app_config.dart';
import '../models/market.dart';

/// Wanted requests, market trends, document checks, agency teams, landmarks
/// and the agent tools that run through Cloud Functions.
class MarketService {
  MarketService({FirebaseFirestore? db, FirebaseFunctions? functions})
    : _db = db ?? FirebaseFirestore.instance,
      _functions = functions ?? FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> args) async {
    final result = await _functions.httpsCallable(name).call<Map<String, dynamic>>(args);
    return Map<String, dynamic>.from(result.data);
  }

  // ---------- wanted ----------

  Stream<List<WantedRequest>> watchOpenWanted({String? district}) {
    Query<Map<String, dynamic>> q = _db.collection('wanted').where('status', isEqualTo: 'open');
    return q
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (s) => s.docs.map(WantedRequest.fromDoc).where((w) => district == null || w.district == district).toList(),
        );
  }

  Stream<List<WantedRequest>> watchMyWanted(String uid) => _db
      .collection('wanted')
      .where('userId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(WantedRequest.fromDoc).toList());

  Future<void> postWanted(WantedRequest w) => _db.collection('wanted').add(w.toNewDoc());

  Future<void> setWantedOpen(String id, bool open) => _db.collection('wanted').doc(id).update({
    'status': open ? 'open' : 'closed',
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> deleteWanted(String id) => _db.collection('wanted').doc(id).delete();

  // ---------- trends ----------

  Stream<LandTrends> watchTrends() => _db.collection('stats').doc('landTrends').snapshots().map(LandTrends.fromDoc);

  Future<void> refreshTrends() => _call('adminRefreshTrends', {});

  // ---------- document checks ----------

  Stream<List<DeedCheck>> watchMyDeedChecks(String uid) => _db
      .collection('deedChecks')
      .where('userId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(DeedCheck.fromDoc).toList());

  Stream<List<DeedCheck>> watchAllDeedChecks() => _db
      .collection('deedChecks')
      .orderBy('createdAt', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => s.docs.map(DeedCheck.fromDoc).toList());

  Future<void> updateDeedCheck(String id, {required String status, String? lawyerName, String? report}) =>
      _db.collection('deedChecks').doc(id).update({
        'status': status,
        'lawyerName': ?lawyerName,
        'report': ?report,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  // ---------- agent tools ----------

  Future<DateTime?> useBoostCredit(String listingId) async {
    final r = await _call('useBoostCredit', {'listingId': listingId});
    return DateTime.tryParse('${r['boostedUntil']}');
  }

  /// Returns (created, errors as "Row 3: reason").
  Future<(int, List<String>)> bulkCreate(List<Map<String, String>> rows) async {
    final r = await _call('bulkCreateListings', {'rows': rows});
    final errors = (r['errors'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => 'Row ${e['row']}: ${e['error']}')
        .toList();
    return ((r['created'] as num?)?.toInt() ?? 0, errors);
  }

  Stream<Agency?> watchAgency(String agencyId) =>
      _db.collection('agencies').doc(agencyId).snapshots().map((s) => s.exists ? Agency.fromDoc(s) : null);

  Future<void> createAgency(String name) => _call('createAgency', {'name': name});

  Future<void> addAgencyMember(String email) => _call('addAgencyMember', {'email': email});

  Future<void> removeAgencyMember(String uid) => _call('removeAgencyMember', {'uid': uid});

  // ---------- landmarks ----------

  Stream<List<Landmark>> watchLandmarks() =>
      _db.collection('landmarks').limit(500).snapshots().map((s) => s.docs.map(Landmark.fromDoc).toList());

  Future<void> addLandmark({required String name, required String type, required double lat, required double lng}) =>
      _db.collection('landmarks').add({'name': name.trim(), 'type': type, 'lat': lat, 'lng': lng});

  Future<void> deleteLandmark(String id) => _db.collection('landmarks').doc(id).delete();
}
