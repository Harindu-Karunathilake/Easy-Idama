import 'package:easy_idama/core/constants.dart';
import 'package:easy_idama/core/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Fmt.price', () {
    test('formats rupees with separators', () {
      expect(Fmt.price(12500000), 'Rs 12,500,000');
      expect(Fmt.price(999.6), 'Rs 1,000');
    });
    test('zero or missing price is on request', () {
      expect(Fmt.price(0), 'Price on request');
      expect(Fmt.price(null), 'Price on request');
    });
    test('other currencies use their code', () {
      expect(Fmt.price(5000, currency: 'USD'), 'USD 5,000');
    });
  });

  group('Fmt.priceShort', () {
    test('uses K, M and B', () {
      expect(Fmt.priceShort(850000), 'Rs 850K');
      expect(Fmt.priceShort(12500000), 'Rs 12.5M');
      expect(Fmt.priceShort(2000000), 'Rs 2M');
      expect(Fmt.priceShort(1250000000), 'Rs 1.25B');
      expect(Fmt.priceShort(500), 'Rs 500');
    });
  });

  group('Fmt.size', () {
    test('pluralises units', () {
      expect(Fmt.size(20, SizeUnit.perches), '20 perches');
      expect(Fmt.size(1, SizeUnit.perches), '1 perch');
      expect(Fmt.size(1, SizeUnit.acres), '1 acre');
      expect(Fmt.size(1.5, SizeUnit.acres), '1.5 acres');
      expect(Fmt.size(1200, SizeUnit.sqft), '1,200 sq ft');
      expect(Fmt.size(0.25, SizeUnit.acres), '0.25 acres');
    });
    test('empty for missing size', () {
      expect(Fmt.size(null, SizeUnit.perches), '');
      expect(Fmt.size(0, SizeUnit.perches), '');
    });
  });

  group('Fmt.pricePerPerch', () {
    test('converts acres to perches', () {
      // 1 acre = 160 perches, so Rs 16M / acre = Rs 100K / perch.
      expect(Fmt.pricePerPerch(16000000, 1, SizeUnit.acres), 'Rs 100K / perch');
    });
    test('not shown without a size or for square feet', () {
      expect(Fmt.pricePerPerch(1000000, null, SizeUnit.perches), isNull);
      expect(Fmt.pricePerPerch(1000000, 1000, SizeUnit.sqft), isNull);
      expect(Fmt.pricePerPerch(0, 10, SizeUnit.perches), isNull);
    });
  });

  group('Fmt.parsePrice', () {
    test('reads plain and formatted numbers', () {
      expect(Fmt.parsePrice('12,500,000'), 12500000);
      expect(Fmt.parsePrice(' 450000 '), 450000);
    });
    test('reads Rs/LKR prefixes and K/M/B suffixes', () {
      expect(Fmt.parsePrice('Rs. 12.5M'), 12500000);
      expect(Fmt.parsePrice('LKR 850k'), 850000);
      expect(Fmt.parsePrice('3mn'), 3000000);
      expect(Fmt.parsePrice('1.2bn'), closeTo(1.2e9, 1));
    });
    test('rejects junk', () {
      expect(Fmt.parsePrice(''), isNull);
      expect(Fmt.parsePrice('abc'), isNull);
    });
  });

  group('Fmt.relative', () {
    final now = DateTime(2026, 3, 12, 15, 0);
    test('recent times', () {
      expect(Fmt.relative(now.subtract(const Duration(seconds: 20)), now: now), 'just now');
      expect(Fmt.relative(now.subtract(const Duration(minutes: 5)), now: now), '5m ago');
      expect(Fmt.relative(now.subtract(const Duration(hours: 3)), now: now), '3h ago');
    });
    test('yesterday and older', () {
      expect(Fmt.relative(DateTime(2026, 3, 11, 23, 0), now: now), 'Yesterday');
      expect(Fmt.relative(DateTime(2026, 1, 2), now: now), '2 Jan');
      expect(Fmt.relative(DateTime(2025, 1, 2), now: now), '2 Jan 2025');
    });
  });
}
