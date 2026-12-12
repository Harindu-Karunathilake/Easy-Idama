import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    this.phone,
    this.photoUrl,
    this.role = 'user',
    this.status = 'active',
    this.notificationsEnabled = true,
    this.isAgent = false,
    this.agencyName = '',
    this.bio = '',
    this.language,
    this.boostCredits = 0,
    this.agencyId,
    this.createdAt,
  });

  final String uid;
  final String name;
  final String email;
  final String? phone;
  final String? photoUrl;
  final String role;
  final String status;
  final bool notificationsEnabled;

  /// Property agents get an "Agent" badge on their public profile.
  final bool isAgent;
  final String agencyName;

  /// Short public description shown on the seller profile.
  final String bio;

  /// App language ('en', 'si', 'ta') for server notifications.
  final String? language;

  /// Prepaid boosts (one credit = 7 days), bought in packs.
  final int boostCredits;

  /// The agency team this user belongs to, set by Cloud Functions.
  final String? agencyId;
  final DateTime? createdAt;

  bool get isAdmin => role == 'admin' && !isSuspended;

  /// The first version stored "inactive"; Cloud Functions now use "suspended".
  bool get isSuspended => status == 'suspended' || status == 'inactive';

  String get firstName {
    final n = name.trim();
    if (n.isEmpty) return 'there';
    return n.split(RegExp(r'\s+')).first;
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final created = d['createdAt'];
    return AppUser(
      uid: doc.id,
      name: (d['name'] as String?)?.trim() ?? '',
      email: (d['email'] as String?) ?? '',
      phone: d['phone'] as String?,
      photoUrl: d['profileImageUrl'] as String?,
      role: (d['role'] as String?) ?? 'user',
      status: ((d['status'] as String?) ?? 'active').toLowerCase(),
      notificationsEnabled: d['notificationsEnabled'] != false,
      isAgent: d['isAgent'] == true,
      agencyName: (d['agencyName'] as String?) ?? '',
      bio: (d['bio'] as String?) ?? '',
      language: d['language'] as String?,
      boostCredits: (d['boostCredits'] as num?)?.toInt() ?? 0,
      agencyId: d['agencyId'] as String?,
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}
