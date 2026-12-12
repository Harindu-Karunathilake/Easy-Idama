import 'package:cloud_firestore/cloud_firestore.dart';

/// A seller's public profile (PublicProfiles/{uid}). Users documents are
/// private, so Cloud Functions copy the public parts here and add the rating
/// and reply-time stats.
class PublicProfile {
  const PublicProfile({
    required this.uid,
    this.name = '',
    this.photoUrl,
    this.isAgent = false,
    this.agencyName = '',
    this.bio = '',
    this.phoneVerified = false,
    this.joinedAt,
    this.ratingCount = 0,
    this.ratingAverage = 0,
    this.replyCount = 0,
    this.replyMinutesTotal = 0,
  });

  final String uid;
  final String name;
  final String? photoUrl;
  final bool isAgent;
  final String agencyName;
  final String bio;

  /// The account signed in with a phone number (checked by Firebase Auth).
  final bool phoneVerified;
  final DateTime? joinedAt;
  final int ratingCount;
  final double ratingAverage;
  final int replyCount;
  final int replyMinutesTotal;

  bool get hasRatings => ratingCount > 0;

  /// Average reply time, once there are enough replies to be meaningful.
  Duration? get typicalReply => replyCount < 3 ? null : Duration(minutes: (replyMinutesTotal / replyCount).round());

  /// "Usually replies within an hour" and similar, or null.
  String? get replyLabel {
    final d = typicalReply;
    if (d == null) return null;
    if (d.inMinutes <= 60) return 'Usually replies within an hour';
    if (d.inHours < 6) return 'Usually replies within a few hours';
    if (d.inHours <= 24) return 'Usually replies within a day';
    return 'Usually replies within a few days';
  }

  factory PublicProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final joined = d['joinedAt'];
    return PublicProfile(
      uid: doc.id,
      name: (d['name'] as String?)?.trim() ?? '',
      photoUrl: d['photoUrl'] as String?,
      isAgent: d['isAgent'] == true,
      agencyName: (d['agencyName'] as String?) ?? '',
      bio: (d['bio'] as String?) ?? '',
      phoneVerified: d['phoneVerified'] == true,
      joinedAt: joined is Timestamp ? joined.toDate() : null,
      ratingCount: (d['ratingCount'] as num?)?.toInt() ?? 0,
      ratingAverage: (d['ratingAverage'] as num?)?.toDouble() ?? 0,
      replyCount: (d['replyCount'] as num?)?.toInt() ?? 0,
      replyMinutesTotal: (d['replyMinutesTotal'] as num?)?.toInt() ?? 0,
    );
  }
}

/// PublicProfiles/{sellerUid}/reviews/{reviewerUid}: one per reviewer.
class Review {
  const Review({
    required this.reviewerId,
    required this.rating,
    this.text = '',
    this.reviewerName = '',
    this.reviewerPhotoUrl,
    this.updatedAt,
  });

  final String reviewerId;
  final int rating;
  final String text;
  final String reviewerName;
  final String? reviewerPhotoUrl;
  final DateTime? updatedAt;

  factory Review.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final updated = d['updatedAt'] ?? d['createdAt'];
    return Review(
      reviewerId: doc.id,
      rating: ((d['rating'] as num?)?.toInt() ?? 0).clamp(0, 5),
      text: (d['text'] as String?) ?? '',
      reviewerName: (d['reviewerName'] as String?) ?? 'Easy Idama user',
      reviewerPhotoUrl: d['reviewerPhotoUrl'] as String?,
      updatedAt: updated is Timestamp ? updated.toDate() : null,
    );
  }
}
