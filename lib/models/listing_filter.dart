import '../core/constants.dart';
import '../core/formatters.dart';
import 'listing.dart';

enum ListingSort {
  newest('Newest first'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low'),
  sizeLarge('Size: largest first');

  const ListingSort(this.label);
  final String label;
}

/// Search filters. Category and district run on the server; the rest are
/// applied in the app by [apply].
class ListingFilter {
  const ListingFilter({
    this.query = '',
    this.category,
    this.district,
    this.minPrice,
    this.maxPrice,
    this.minPerches,
    this.maxPerches,
    this.verifiedOnly = false,
    this.sort = ListingSort.newest,
    this.purpose,
  });

  final String query;
  final String? category;
  final String? district;
  final double? minPrice;
  final double? maxPrice;
  final double? minPerches;
  final double? maxPerches;
  final bool verifiedOnly;
  final ListingSort sort;

  /// 'sale', 'rent' or 'lease' (ListingPurpose.key); null shows all.
  final String? purpose;

  /// Number of filters set (excluding the keyword and sort) for the badge.
  int get activeCount => [
    category,
    district,
    minPrice,
    maxPrice,
    minPerches,
    maxPerches,
    verifiedOnly ? true : null,
    purpose,
  ].where((v) => v != null).length;

  bool get isEmpty => query.trim().isEmpty && activeCount == 0;

  List<Listing> apply(Iterable<Listing> listings) {
    final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

    final result = listings.where((l) {
      if (category != null && l.category != category) return false;
      if (district != null && l.district != district) return false;
      if (verifiedOnly && !l.isVerified) return false;
      if (purpose != null && l.purpose.key != purpose) return false;
      if (minPrice != null && (l.price <= 0 || l.price < minPrice!)) return false;
      if (maxPrice != null && (l.price <= 0 || l.price > maxPrice!)) return false;
      if (minPerches != null || maxPerches != null) {
        final size = l.size;
        if (size == null) return false;
        final perches = l.sizeUnit.toPerches(size);
        if (minPerches != null && perches < minPerches!) return false;
        if (maxPerches != null && perches > maxPerches!) return false;
      }
      if (words.isNotEmpty) {
        final text = l.searchText;
        if (!words.every(text.contains)) return false;
      }
      return true;
    }).toList();

    int byDate(Listing a, Listing b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000));

    switch (sort) {
      case ListingSort.newest:
        result.sort(byDate);
      case ListingSort.priceLow:
        result.sort((a, b) => _priceKey(a).compareTo(_priceKey(b)));
      case ListingSort.priceHigh:
        result.sort((a, b) => b.price.compareTo(a.price));
      case ListingSort.sizeLarge:
        result.sort((a, b) => _perches(b).compareTo(_perches(a)));
    }
    return result;
  }

  // Listings without a price sort last when sorting cheapest first.
  static double _priceKey(Listing l) => l.price <= 0 ? double.infinity : l.price;

  static double _perches(Listing l) => l.size == null ? 0 : l.sizeUnit.toPerches(l.size!);

  ListingFilter copyWith({
    String? query,
    String? Function()? category,
    String? Function()? district,
    double? Function()? minPrice,
    double? Function()? maxPrice,
    double? Function()? minPerches,
    double? Function()? maxPerches,
    bool? verifiedOnly,
    ListingSort? sort,
    String? Function()? purpose,
  }) {
    return ListingFilter(
      query: query ?? this.query,
      category: category != null ? category() : this.category,
      district: district != null ? district() : this.district,
      minPrice: minPrice != null ? minPrice() : this.minPrice,
      maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
      minPerches: minPerches != null ? minPerches() : this.minPerches,
      maxPerches: maxPerches != null ? maxPerches() : this.maxPerches,
      verifiedOnly: verifiedOnly ?? this.verifiedOnly,
      sort: sort ?? this.sort,
      purpose: purpose != null ? purpose() : this.purpose,
    );
  }

  ListingFilter cleared() => ListingFilter(query: query, sort: sort);

  /// Stored in Users/{uid}/savedSearches/{id}.filter and matched by the
  /// saved-search alert function (functions/src/growth.js matchesSearch).
  Map<String, dynamic> toMap() => {
    if (query.trim().isNotEmpty) 'query': query.trim(),
    'category': ?category,
    'district': ?district,
    'purpose': ?purpose,
    'minPrice': ?minPrice,
    'maxPrice': ?maxPrice,
    'minPerches': ?minPerches,
    'maxPerches': ?maxPerches,
    if (verifiedOnly) 'verifiedOnly': true,
  };

  factory ListingFilter.fromMap(Map<String, dynamic>? m) {
    final d = m ?? const {};
    double? n(Object? v) => v is num ? v.toDouble() : null;
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    return ListingFilter(
      query: s(d['query']) ?? '',
      category: s(d['category']),
      district: s(d['district']),
      minPrice: n(d['minPrice']),
      maxPrice: n(d['maxPrice']),
      minPerches: n(d['minPerches']),
      maxPerches: n(d['maxPerches']),
      verifiedOnly: d['verifiedOnly'] == true,
      purpose: s(d['purpose']),
    );
  }

  /// "Land in Galle · up to Rs 10M · 10+ perches" for saved-search names.
  String get summary {
    final what = category ?? 'Property';
    final forWhat = switch (purpose) {
      'rent' => ' for rent',
      'lease' => ' for lease',
      _ => '',
    };
    final parts = <String>[district == null ? '$what$forWhat' : '$what$forWhat in $district'];
    if (query.trim().isNotEmpty) parts.add('"${query.trim()}"');
    if (minPrice != null && maxPrice != null) {
      parts.add('${Fmt.priceShort(minPrice)} to ${Fmt.priceShort(maxPrice)}');
    } else if (maxPrice != null) {
      parts.add('up to ${Fmt.priceShort(maxPrice)}');
    } else if (minPrice != null) {
      parts.add('from ${Fmt.priceShort(minPrice)}');
    }
    if (minPerches != null && maxPerches != null) {
      parts.add('${_n(minPerches!)}-${_n(maxPerches!)} perches');
    } else if (minPerches != null) {
      parts.add('${_n(minPerches!)}+ perches');
    } else if (maxPerches != null) {
      parts.add('up to ${_n(maxPerches!)} perches');
    }
    if (verifiedOnly) parts.add('verified only');
    return parts.join(' · ');
  }

  static String _n(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  static const categories = ListingCategories.all;
}
