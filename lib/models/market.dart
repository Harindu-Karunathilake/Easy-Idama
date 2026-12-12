import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _date(Object? v) => v is Timestamp ? v.toDate() : null;
double? _double(Object? v) => v is num ? v.toDouble() : null;

/// A buyer's "wanted" post: what they are looking for and their budget.
class WantedRequest {
  const WantedRequest({
    required this.id,
    required this.userId,
    required this.userName,
    required this.category,
    required this.district,
    this.purpose = 'sale',
    this.maxPrice,
    this.minPerches,
    this.note = '',
    this.open = true,
    this.notifiedSellers = 0,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String category;
  final String district;
  final String purpose;
  final double? maxPrice;
  final double? minPerches;
  final String note;
  final bool open;
  final int notifiedSellers;
  final DateTime? createdAt;

  factory WantedRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return WantedRequest(
      id: doc.id,
      userId: (d['userId'] as String?) ?? '',
      userName: (d['userName'] as String?) ?? 'Buyer',
      category: (d['category'] as String?) ?? 'Land',
      district: (d['district'] as String?) ?? '',
      purpose: (d['purpose'] as String?) ?? 'sale',
      maxPrice: _double(d['maxPrice']),
      minPerches: _double(d['minPerches']),
      note: (d['note'] as String?) ?? '',
      open: d['status'] != 'closed',
      notifiedSellers: (d['notifiedSellers'] as num?)?.toInt() ?? 0,
      createdAt: _date(d['createdAt']),
    );
  }

  Map<String, dynamic> toNewDoc() => {
    'userId': userId,
    'userName': userName,
    'category': category,
    'district': district,
    'purpose': purpose,
    'maxPrice': maxPrice,
    'minPerches': minPerches,
    'note': note.trim(),
    'status': 'open',
    'createdAt': FieldValue.serverTimestamp(),
  };

  /// "A house to rent in Kandy" (matches describeWanted in functions/src/market.js).
  String get headline {
    final what = switch (category) {
      'House' => 'A house',
      'Apartment' => 'An apartment',
      'Commercial' => 'Commercial property',
      _ => 'Land',
    };
    final forWhat = switch (purpose) {
      'rent' => ' to rent',
      'lease' => ' to lease',
      _ => '',
    };
    return '$what$forWhat in $district';
  }
}

/// Median land price per perch for one district and month.
class TrendPoint {
  const TrendPoint(this.month, this.median, this.count);

  /// "2026-11"
  final String month;
  final double median;
  final int count;
}

class LandTrends {
  const LandTrends({this.districts = const {}, this.updatedAt});

  /// District → points sorted by month.
  final Map<String, List<TrendPoint>> districts;
  final DateTime? updatedAt;

  factory LandTrends.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final raw = doc.data()?['districts'];
    final out = <String, List<TrendPoint>>{};
    if (raw is Map) {
      raw.forEach((district, months) {
        if (months is! Map) return;
        final points = <TrendPoint>[];
        months.forEach((month, v) {
          if (v is Map && v['median'] is num) {
            points.add(TrendPoint('$month', (v['median'] as num).toDouble(), (v['count'] as num?)?.toInt() ?? 0));
          }
        });
        points.sort((a, b) => a.month.compareTo(b.month));
        if (points.isNotEmpty) out['$district'] = points;
      });
    }
    return LandTrends(districts: out, updatedAt: _date(doc.data()?['updatedAt']));
  }

  /// Change from the first to the last month shown, as a fraction (0.08 = +8%).
  static double? change(List<TrendPoint> points) {
    if (points.length < 2 || points.first.median <= 0) return null;
    return points.last.median / points.first.median - 1;
  }
}

/// A paid check of a listing's deed and plan by a lawyer from the directory.
class DeedCheck {
  const DeedCheck({
    required this.id,
    required this.userId,
    required this.listingId,
    required this.listingName,
    required this.status,
    this.note = '',
    this.lawyerName,
    this.report,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String listingId;
  final String listingName;
  final String status;
  final String note;
  final String? lawyerName;
  final String? report;
  final DateTime? createdAt;

  static const statuses = ['paid', 'assigned', 'in_progress', 'completed', 'cancelled'];

  static String labelFor(String status) => switch (status) {
    'paid' => 'Booked',
    'assigned' => 'Lawyer assigned',
    'in_progress' => 'Checking documents',
    'completed' => 'Report ready',
    'cancelled' => 'Cancelled',
    _ => status,
  };

  String get statusLabel => labelFor(status);

  factory DeedCheck.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return DeedCheck(
      id: doc.id,
      userId: (d['userId'] as String?) ?? '',
      listingId: (d['listingId'] as String?) ?? '',
      listingName: (d['listingName'] as String?) ?? '',
      status: (d['status'] as String?) ?? 'paid',
      note: (d['note'] as String?) ?? '',
      lawyerName: d['lawyerName'] as String?,
      report: d['report'] as String?,
      createdAt: _date(d['createdAt']),
    );
  }
}

class Agency {
  const Agency({required this.id, required this.name, required this.ownerId, this.memberIds = const []});

  final String id;
  final String name;
  final String ownerId;
  final List<String> memberIds;

  factory Agency.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Agency(
      id: doc.id,
      name: (d['name'] as String?) ?? '',
      ownerId: (d['ownerId'] as String?) ?? '',
      memberIds: (d['memberIds'] as List?)?.whereType<String>().toList() ?? const [],
    );
  }
}

/// A point shown on the map's landmarks layer (expressway exits, hospitals…).
class Landmark {
  const Landmark({required this.id, required this.name, required this.type, required this.lat, required this.lng});

  final String id;
  final String name;
  final String type;
  final double lat;
  final double lng;

  static const types = {
    'expressway': 'Expressway exit',
    'railway': 'Railway station',
    'hospital': 'Hospital',
    'school': 'School',
    'town': 'Town centre',
  };

  factory Landmark.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Landmark(
      id: doc.id,
      name: (d['name'] as String?) ?? '',
      type: (d['type'] as String?) ?? 'town',
      lat: _double(d['lat']) ?? 0,
      lng: _double(d['lng']) ?? 0,
    );
  }
}
