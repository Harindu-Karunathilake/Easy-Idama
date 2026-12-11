import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';

enum ListingStatus {
  pending,
  approved,
  rejected,
  sold;

  static ListingStatus parse(Object? raw) => switch (raw) {
    'approved' => ListingStatus.approved,
    'rejected' => ListingStatus.rejected,
    'sold' => ListingStatus.sold,
    _ => ListingStatus.pending,
  };

  String get label => switch (this) {
    ListingStatus.pending => 'In review',
    ListingStatus.approved => 'Live',
    ListingStatus.rejected => 'Needs changes',
    ListingStatus.sold => 'Sold',
  };
}

enum VerificationStatus {
  none,
  pendingReview,
  verified,
  rejected;

  static VerificationStatus parse(Object? raw) => switch (raw) {
    'pending_review' => VerificationStatus.pendingReview,
    'verified' => VerificationStatus.verified,
    'rejected' => VerificationStatus.rejected,
    _ => VerificationStatus.none,
  };

  String get key => switch (this) {
    VerificationStatus.none => 'none',
    VerificationStatus.pendingReview => 'pending_review',
    VerificationStatus.verified => 'verified',
    VerificationStatus.rejected => 'rejected',
  };
}

/// A property listing. Field names stay compatible with listings created by
/// the first version of the app (name, userId, location, imageUrls…).
class Listing {
  const Listing({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.price,
    this.currency = 'LKR',
    this.negotiable = false,
    this.size,
    this.sizeUnit = SizeUnit.perches,
    this.district = '',
    this.location = '',
    this.lat,
    this.lng,
    this.imageUrls = const [],
    this.features = const [],
    required this.ownerId,
    this.ownerName = '',
    this.ownerPhotoUrl,
    this.contactPhone,
    this.status = ListingStatus.pending,
    this.rejectionReason,
    this.verificationStatus = VerificationStatus.none,
    this.verificationNote,
    this.featured = false,
    this.boostedUntil,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final double price;
  final String currency;
  final bool negotiable;
  final double? size;
  final SizeUnit sizeUnit;
  final String district;
  final String location;
  final double? lat;
  final double? lng;
  final List<String> imageUrls;
  final List<String> features;
  final String ownerId;
  final String ownerName;
  final String? ownerPhotoUrl;
  final String? contactPhone;
  final ListingStatus status;
  final String? rejectionReason;
  final VerificationStatus verificationStatus;
  final String? verificationNote;
  final bool featured;

  /// Set when the seller paid to feature the listing (cleared when it ends).
  final DateTime? boostedUntil;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isVerified => verificationStatus == VerificationStatus.verified;
  bool get isLive => status == ListingStatus.approved;
  bool get hasLocation => lat != null && lng != null;
  bool get isBoosted => boostedUntil != null && boostedUntil!.isAfter(DateTime.now());

  /// Size in perches, or null for square-foot sizes and missing sizes.
  double? get perches => size == null || size! <= 0 ? null : sizeUnit.toPerches(size!);
  String? get coverImage => imageUrls.isEmpty ? null : imageUrls.first;

  /// "Kandy · Peradeniya Road" style line for cards.
  String get place {
    final parts = [location.trim(), district.trim()].where((s) => s.isNotEmpty).toList();
    if (parts.length == 2 && parts[0].toLowerCase().contains(parts[1].toLowerCase())) {
      return parts[0];
    }
    return parts.join(', ');
  }

  /// Lower-cased text used for keyword search.
  String get searchText => '$title $description $location $district $category ${features.join(' ')}'.toLowerCase();

  factory Listing.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Listing.fromMap(doc.id, doc.data() ?? const {});

  factory Listing.fromMap(String id, Map<String, dynamic> d) {
    final geo = d['geo'];
    return Listing(
      id: id,
      title: _string(d['name']).isEmpty ? 'Untitled property' : _string(d['name']),
      description: _string(d['description']),
      category: ListingCategories.normalize(d['category'] as String?),
      price: _toDouble(d['price']) ?? 0,
      currency: _string(d['currency']).isEmpty ? 'LKR' : _string(d['currency']),
      negotiable: d['priceNegotiable'] == true,
      size: _toDouble(d['landSize']),
      sizeUnit: SizeUnit.fromKey(d['landSizeUnit'] as String?),
      district: _string(d['district']),
      location: _string(d['location']),
      lat: geo is GeoPoint ? geo.latitude : null,
      lng: geo is GeoPoint ? geo.longitude : null,
      imageUrls: _stringList(d['imageUrls']),
      features: _stringList(d['features']),
      ownerId: _string(d['userId']),
      ownerName: _string(d['ownerName']),
      ownerPhotoUrl: d['ownerPhotoUrl'] as String?,
      contactPhone: (d['contactPhone'] as String?)?.trim().isEmpty ?? true ? null : d['contactPhone'] as String,
      status: ListingStatus.parse(d['status']),
      rejectionReason: d['rejectionReason'] as String?,
      verificationStatus: VerificationStatus.parse(d['verificationStatus']),
      verificationNote: d['verificationNote'] as String?,
      featured: d['featured'] == true,
      boostedUntil: _toDate(d['boostedUntil']),
      createdAt: _toDate(d['createdAt']),
      updatedAt: _toDate(d['updatedAt']),
    );
  }

  /// Seller-editable fields. Status and verification fields are set by the
  /// service (create/edit) or by admins, never from here.
  Map<String, dynamic> toEditableMap() => {
    'name': title.trim(),
    'description': description.trim(),
    'category': category,
    'price': price,
    'currency': currency,
    'priceNegotiable': negotiable,
    'landSize': size,
    'landSizeUnit': sizeUnit.key,
    'district': district,
    'location': location.trim(),
    'geo': hasLocation ? GeoPoint(lat!, lng!) : null,
    'imageUrls': imageUrls,
    'features': features,
    'ownerName': ownerName,
    'ownerPhotoUrl': ownerPhotoUrl,
    'contactPhone': contactPhone,
  };

  Listing copyWith({
    String? title,
    String? description,
    String? category,
    double? price,
    bool? negotiable,
    double? size,
    SizeUnit? sizeUnit,
    String? district,
    String? location,
    double? lat,
    double? lng,
    List<String>? imageUrls,
    List<String>? features,
    String? ownerName,
    String? ownerPhotoUrl,
    String? contactPhone,
  }) {
    return Listing(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      price: price ?? this.price,
      currency: currency,
      negotiable: negotiable ?? this.negotiable,
      size: size ?? this.size,
      sizeUnit: sizeUnit ?? this.sizeUnit,
      district: district ?? this.district,
      location: location ?? this.location,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      imageUrls: imageUrls ?? this.imageUrls,
      features: features ?? this.features,
      ownerId: ownerId,
      ownerName: ownerName ?? this.ownerName,
      ownerPhotoUrl: ownerPhotoUrl ?? this.ownerPhotoUrl,
      contactPhone: contactPhone ?? this.contactPhone,
      status: status,
      rejectionReason: rejectionReason,
      verificationStatus: verificationStatus,
      verificationNote: verificationNote,
      featured: featured,
      boostedUntil: boostedUntil,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

String _string(Object? v) => v is String ? v.trim() : (v?.toString() ?? '');

double? _toDouble(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '').trim());
  return null;
}

List<String> _stringList(Object? v) =>
    v is List ? v.whereType<String>().where((s) => s.trim().isNotEmpty).toList() : const [];

DateTime? _toDate(Object? v) {
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  return null;
}
