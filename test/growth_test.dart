import 'package:easy_idama/core/buyer_tools.dart';
import 'package:easy_idama/core/constants.dart';
import 'package:easy_idama/models/listing.dart';
import 'package:easy_idama/models/listing_filter.dart';
import 'package:easy_idama/state/compare_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Listing _l(String id, {double price = 1000000, double? size = 10, String district = 'Galle', String category = 'Land'}) =>
    Listing(
      id: id,
      title: 'Land',
      description: '',
      category: category,
      price: price,
      size: size,
      sizeUnit: SizeUnit.perches,
      district: district,
      ownerId: 'u1',
    );

void main() {
  group('monthlyRepayment', () {
    test('matches the standard amortisation formula', () {
      // Rs 10M at 12% for 15 years: about Rs 120,017 a month.
      final m = monthlyRepayment(principal: 10000000, annualRatePercent: 12, years: 15);
      expect(m, closeTo(120017, 1));
    });

    test('zero interest splits the loan evenly', () {
      expect(monthlyRepayment(principal: 1200000, annualRatePercent: 0, years: 1), 100000);
    });

    test('no loan means no repayment', () {
      expect(monthlyRepayment(principal: 0, annualRatePercent: 12, years: 10), 0);
    });
  });

  group('areaPriceInsight', () {
    final others = [
      _l('a', price: 1000000), // 100k / perch
      _l('b', price: 1200000), // 120k
      _l('c', price: 1400000), // 140k
      _l('d', price: 9000000, district: 'Colombo'), // other district, ignored
      _l('e', price: 500000, category: 'House'), // other type, ignored
      _l('f', price: 900000, size: null), // no size, ignored
    ];

    test('compares with the median of similar listings', () {
      final insight = areaPriceInsight(_l('me', price: 1080000), others)!;
      expect(insight.sampleSize, 3);
      expect(insight.medianPerPerch, 120000);
      expect(insight.listingPerPerch, 108000);
      expect(insight.differencePercent, closeTo(-10, 0.001));
      expect(insight.aboutAverage, isFalse);
    });

    test('needs at least three comparable listings', () {
      expect(areaPriceInsight(_l('me'), others.take(2)), isNull);
    });

    test('skips listings without a price or size', () {
      expect(areaPriceInsight(_l('me', size: null), others), isNull);
      expect(areaPriceInsight(_l('me', price: 0), others), isNull);
    });

    test('does not compare a listing with itself', () {
      final withSelf = [...others.take(2), _l('me', price: 5000000)];
      expect(areaPriceInsight(_l('me', price: 5000000), withSelf), isNull);
    });
  });

  group('nearby towns', () {
    test('distance between Colombo and Kandy is about 94 km in a straight line', () {
      expect(distanceKm(6.9271, 79.8612, 7.2906, 80.6337), closeTo(94, 2));
    });

    test('a point in Galle fort is nearest to Galle', () {
      final towns = nearestTowns(6.0260, 80.2170);
      expect(towns.first.$1.name, 'Galle');
      expect(towns.first.$2, lessThan(5));
      expect(towns, hasLength(3));
    });
  });

  group('saved search filters', () {
    test('round-trip through the stored map', () {
      const f = ListingFilter(
        query: ' sea view ',
        category: 'Land',
        district: 'Galle',
        maxPrice: 10000000,
        minPerches: 10,
        verifiedOnly: true,
      );
      final back = ListingFilter.fromMap(f.toMap());
      expect(back.query, 'sea view');
      expect(back.category, 'Land');
      expect(back.district, 'Galle');
      expect(back.maxPrice, 10000000);
      expect(back.minPerches, 10);
      expect(back.verifiedOnly, isTrue);
      expect(back.minPrice, isNull);
    });

    test('empty filters store nothing', () {
      expect(const ListingFilter().toMap(), isEmpty);
    });

    test('summary reads naturally', () {
      const f = ListingFilter(category: 'Land', district: 'Galle', maxPrice: 10000000, minPerches: 10);
      expect(f.summary, startsWith('Land in Galle · up to '));
      expect(f.summary, endsWith('10+ perches'));
    });
  });

  group('CompareStore', () {
    test('holds at most three listings', () async {
      SharedPreferences.setMockInitialValues({});
      final store = CompareStore(await SharedPreferences.getInstance());
      expect(store.toggle('a'), isTrue);
      expect(store.toggle('b'), isTrue);
      expect(store.toggle('c'), isTrue);
      expect(store.isFull, isTrue);
      expect(store.toggle('d'), isFalse);
      expect(store.ids, ['a', 'b', 'c']);
      expect(store.toggle('b'), isTrue);
      expect(store.ids, ['a', 'c']);
      store.clear();
      expect(store.ids, isEmpty);
    });
  });
}
