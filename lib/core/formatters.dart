import 'package:intl/intl.dart';

import 'constants.dart';

class Fmt {
  Fmt._();

  static final _full = NumberFormat.decimalPattern('en_US');

  /// "Rs 12,500,000"
  static String price(num? value, {String currency = 'LKR'}) {
    if (value == null || value <= 0) return 'Price on request';
    final symbol = currency == 'LKR' ? 'Rs' : currency;
    return '$symbol ${_full.format(value.round())}';
  }

  /// "Rs 12.5M", "Rs 850K" for tight spaces such as cards and map pins.
  static String priceShort(num? value, {String currency = 'LKR'}) {
    if (value == null || value <= 0) return 'On request';
    final symbol = currency == 'LKR' ? 'Rs' : currency;
    final v = value.toDouble();
    if (v >= 1e9) return '$symbol ${_trim(v / 1e9)}B';
    if (v >= 1e6) return '$symbol ${_trim(v / 1e6)}M';
    if (v >= 1e3) return '$symbol ${_trim(v / 1e3)}K';
    return '$symbol ${v.round()}';
  }

  static String _trim(double v) {
    final s = v.toStringAsFixed(v >= 100 ? 0 : (v >= 10 ? 1 : 2));
    return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
  }

  /// "20 perches", "1.5 acres"
  static String size(double? value, SizeUnit unit) {
    if (value == null || value <= 0) return '';
    // Thousands separators, up to two decimals: 1,150 / 1.5 / 0.25.
    final number = (NumberFormat.decimalPattern('en_US')..maximumFractionDigits = 2).format(value);
    final one = value == 1;
    final label = switch (unit) {
      SizeUnit.perches => one ? 'perch' : 'perches',
      SizeUnit.acres => one ? 'acre' : 'acres',
      SizeUnit.sqft => 'sq ft',
    };
    return '$number $label';
  }

  /// Price per perch for land; null when it doesn't apply.
  static String? pricePerPerch(num? price, double? size, SizeUnit unit) {
    if (price == null || price <= 0 || size == null || size <= 0 || unit == SizeUnit.sqft) {
      return null;
    }
    final perches = unit.toPerches(size);
    if (perches <= 0) return null;
    return '${Fmt.priceShort(price / perches)} / perch';
  }

  static String date(DateTime? d) => d == null ? '' : DateFormat('d MMM yyyy').format(d);

  static String time(DateTime? d) => d == null ? '' : DateFormat('h:mm a').format(d);

  static String dateTime(DateTime? d) =>
      d == null ? '' : DateFormat('EEE, d MMM · h:mm a').format(d);

  /// "just now", "5m", "3h", "Yesterday", "12 Mar"
  static String relative(DateTime? d, {DateTime? now}) {
    if (d == null) return '';
    final ref = now ?? DateTime.now();
    final diff = ref.difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24 && ref.day == d.day) return '${diff.inHours}h ago';
    final yesterday = DateTime(ref.year, ref.month, ref.day - 1);
    if (d.year == yesterday.year && d.month == yesterday.month && d.day == yesterday.day) {
      return 'Yesterday';
    }
    if (diff.inDays < 7) return DateFormat('EEEE').format(d);
    if (d.year == ref.year) return DateFormat('d MMM').format(d);
    return DateFormat('d MMM yyyy').format(d);
  }

  /// Turns user-typed prices such as "12,500,000" or "12.5m" into numbers.
  static double? parsePrice(String input) {
    var s = input.trim().toLowerCase().replaceAll(',', '').replaceAll(' ', '');
    s = s.replaceFirst(RegExp(r'^(rs\.?|lkr)'), '');
    if (s.isEmpty) return null;
    var multiplier = 1.0;
    if (s.endsWith('m') || s.endsWith('mn')) {
      multiplier = 1e6;
      s = s.replaceFirst(RegExp(r'mn?$'), '');
    } else if (s.endsWith('k')) {
      multiplier = 1e3;
      s = s.substring(0, s.length - 1);
    } else if (s.endsWith('b') || s.endsWith('bn')) {
      multiplier = 1e9;
      s = s.replaceFirst(RegExp(r'bn?$'), '');
    }
    final v = double.tryParse(s);
    return v == null ? null : v * multiplier;
  }
}
