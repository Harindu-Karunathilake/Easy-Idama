import 'package:cloud_firestore/cloud_firestore.dart';

/// In-app notification written by Cloud Functions to
/// Users/{uid}/notifications.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.data = const {},
    this.read = false,
    this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final Map<String, String> data;
  final bool read;
  final DateTime? createdAt;

  String? get listingId => data['listingId'];

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final rawData = <String, String>{};
    ((d['data'] as Map?) ?? const {}).forEach((k, v) {
      if (k is String && v != null) rawData[k] = v.toString();
    });
    final created = d['createdAt'];
    return AppNotification(
      id: doc.id,
      title: (d['title'] as String?) ?? '',
      body: (d['body'] as String?) ?? '',
      type: (d['type'] as String?) ?? '',
      data: rawData,
      read: d['read'] == true,
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}
