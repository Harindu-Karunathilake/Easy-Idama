import 'package:cloud_firestore/cloud_firestore.dart';

import 'listing_filter.dart';

/// Users/{uid}/savedSearches/{id}. With [alerts] on, a Cloud Function sends a
/// push when a new listing matching [filter] goes live.
class SavedSearch {
  const SavedSearch({required this.id, required this.name, required this.filter, this.alerts = true, this.createdAt});

  final String id;
  final String name;
  final ListingFilter filter;
  final bool alerts;
  final DateTime? createdAt;

  factory SavedSearch.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final created = d['createdAt'];
    final raw = d['filter'];
    return SavedSearch(
      id: doc.id,
      name: (d['name'] as String?) ?? 'Saved search',
      filter: ListingFilter.fromMap(raw is Map ? Map<String, dynamic>.from(raw) : null),
      alerts: d['alerts'] != false,
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}

/// Views, saves and enquiries for one listing (listingStats/{listingId}).
class ListingStats {
  const ListingStats({this.views = 0, this.saves = 0, this.enquiries = 0});

  final int views;
  final int saves;
  final int enquiries;

  factory ListingStats.fromMap(Map<String, dynamic>? d) => ListingStats(
    views: (d?['views'] as num?)?.toInt() ?? 0,
    saves: ((d?['saves'] as num?)?.toInt() ?? 0).clamp(0, 1 << 30),
    enquiries: (d?['enquiries'] as num?)?.toInt() ?? 0,
  );
}
