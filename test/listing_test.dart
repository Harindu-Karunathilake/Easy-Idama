import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_idama/core/constants.dart';
import 'package:easy_idama/models/listing.dart';
import 'package:easy_idama/models/listing_filter.dart';
import 'package:flutter_test/flutter_test.dart';

Listing _l(
  String id, {
  double price = 1000000,
  double? size,
  SizeUnit unit = SizeUnit.perches,
  String category = 'Land',
  String district = 'Kandy',
  bool verified = false,
  DateTime? created,
  String title = 'Land',
}) =>
    Listing(
      id: id,
      title: title,
      description: '',
      category: category,
      price: price,
      size: size,
      sizeUnit: unit,
      district: district,
      ownerId: 'u1',
      verificationStatus: verified ? VerificationStatus.verified : VerificationStatus.none,
      createdAt: created,
    );

void main() {
  group('Listing.fromMap', () {
    test('reads listings saved by the first app version', () {
      final l = Listing.fromMap('a', {
        'name': 'Family home',
        'price': '12,500,000',
        'category': 'Home',
        'landSize': '20',
        'userId': 'u1',
        'imageUrls': ['https://x/1.jpg', '', 42],
      });
      expect(l.title, 'Family home');
      expect(l.price, 12500000);
      expect(l.category, ListingCategories.house);
      expect(l.size, 20);
      expect(l.sizeUnit, SizeUnit.perches);
      expect(l.status, ListingStatus.pending);
      expect(l.verificationStatus, VerificationStatus.none);
      expect(l.imageUrls, ['https://x/1.jpg']);
      expect(l.createdAt, isNull);
    });

    test('reads current fields', () {
      final l = Listing.fromMap('b', {
        'name': 'Paddy land',
        'price': 4500000,
        'category': 'Land',
        'landSize': 1.5,
        'landSizeUnit': 'acres',
        'geo': const GeoPoint(7.29, 80.63),
        'status': 'approved',
        'verificationStatus': 'verified',
        'contactPhone': '  ',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      });
      expect(l.isLive, isTrue);
      expect(l.isVerified, isTrue);
      expect(l.hasLocation, isTrue);
      expect(l.lat, 7.29);
      expect(l.contactPhone, isNull);
      expect(l.createdAt, DateTime(2026, 1, 1));
    });

    test('untitled and unknown values get safe defaults', () {
      final l = Listing.fromMap('c', {});
      expect(l.title, 'Untitled property');
      expect(l.price, 0);
      expect(l.category, ListingCategories.land);
    });
  });

  test('place avoids repeating the district', () {
    expect(Listing.fromMap('a', {'location': 'Kandy town', 'district': 'Kandy'}).place, 'Kandy town');
    expect(Listing.fromMap('a', {'location': 'Peradeniya', 'district': 'Kandy'}).place, 'Peradeniya, Kandy');
    expect(Listing.fromMap('a', {'district': 'Galle'}).place, 'Galle');
  });

  test('toEditableMap keeps first-version field names', () {
    final map = _l('a', size: 10).copyWith(lat: 7, lng: 80).toEditableMap();
    expect(map['name'], 'Land');
    expect(map['landSize'], 10);
    expect(map['geo'], const GeoPoint(7, 80));
    expect(map.containsKey('status'), isFalse);
    expect(map.containsKey('verificationStatus'), isFalse);
  });

  group('ListingFilter', () {
    final items = [
      _l('cheap', price: 2000000, size: 10, created: DateTime(2026, 1, 1)),
      _l('acre', price: 20000000, size: 1, unit: SizeUnit.acres, created: DateTime(2026, 1, 3), verified: true),
      _l('house', price: 35000000, category: 'House', district: 'Colombo', created: DateTime(2026, 1, 2),
          title: 'Modern house with garden'),
      _l('onrequest', price: 0, size: 30, created: DateTime(2026, 1, 4)),
    ];

    test('keyword matches all words in any order', () {
      final r = const ListingFilter(query: 'garden house').apply(items);
      expect(r.map((l) => l.id), ['house']);
    });

    test('size filter converts acres to perches', () {
      final r = const ListingFilter(minPerches: 100).apply(items);
      expect(r.map((l) => l.id), ['acre']);
    });

    test('price range excludes price-on-request listings', () {
      final r = const ListingFilter(maxPrice: 25000000).apply(items);
      expect(r.map((l) => l.id).toSet(), {'cheap', 'acre'});
    });

    test('category, district and verified filters', () {
      expect(const ListingFilter(category: 'House').apply(items).single.id, 'house');
      expect(const ListingFilter(district: 'Colombo').apply(items).single.id, 'house');
      expect(const ListingFilter(verifiedOnly: true).apply(items).single.id, 'acre');
    });

    test('sorting', () {
      expect(const ListingFilter().apply(items).first.id, 'onrequest');
      expect(const ListingFilter(sort: ListingSort.priceLow).apply(items).map((l) => l.id).toList(),
          ['cheap', 'acre', 'house', 'onrequest']);
      expect(const ListingFilter(sort: ListingSort.priceHigh).apply(items).first.id, 'house');
      expect(const ListingFilter(sort: ListingSort.sizeLarge).apply(items).first.id, 'acre');
    });

    test('activeCount ignores the keyword and sort', () {
      expect(const ListingFilter(query: 'x', sort: ListingSort.priceHigh).activeCount, 0);
      expect(const ListingFilter(category: 'Land', verifiedOnly: true, minPrice: 1).activeCount, 3);
      expect(const ListingFilter(category: 'Land').cleared().activeCount, 0);
    });

    test('copyWith can clear nullable fields', () {
      const f = ListingFilter(category: 'Land', district: 'Kandy');
      final cleared = f.copyWith(category: () => null);
      expect(cleared.category, isNull);
      expect(cleared.district, 'Kandy');
    });
  });
}
