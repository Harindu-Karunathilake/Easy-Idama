import 'formatters.dart';

/// Form validators. Each returns null when valid, or a message to show.
class Validators {
  Validators._();

  static final _email = RegExp(r"^[\w.!#$%&'*+/=?^`{|}~-]+@[\w-]+(\.[\w-]+)+$");

  static String? email(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Enter your email address';
    if (!_email.hasMatch(v)) return 'Enter a valid email address';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Enter a password';
    if (v.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Use both letters and numbers';
    }
    return null;
  }

  static String? required(String? value, [String field = 'This field']) {
    return (value ?? '').trim().isEmpty ? '$field is required' : null;
  }

  static String? name(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Enter your name';
    if (v.length < 2) return 'Name is too short';
    if (v.length > 60) return 'Name is too long';
    return null;
  }

  /// Sri Lankan mobile or landline: 0771234567, 077 123 4567, +94771234567.
  static String? phone(String? value, {bool optional = true}) {
    final v = (value ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (v.isEmpty) return optional ? null : 'Enter a phone number';
    if (!RegExp(r'^(\+94|0)\d{9}$').hasMatch(v)) {
      return 'Enter a valid Sri Lankan number, e.g. 0771234567';
    }
    return null;
  }

  /// Normalises to +94XXXXXXXXX for storage and tel: links.
  static String normalizePhone(String value) {
    final v = value.replaceAll(RegExp(r'[\s-]'), '');
    if (v.isEmpty) return '';
    if (v.startsWith('+94')) return v;
    if (v.startsWith('0')) return '+94${v.substring(1)}';
    return v;
  }

  static String? title(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 3) return 'Give your listing a title (3+ characters)';
    if (v.length > 120) return 'Keep the title under 120 characters';
    return null;
  }

  static String? description(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 20) return 'Describe the property in at least 20 characters';
    if (v.length > 5000) return 'Keep the description under 5000 characters';
    return null;
  }

  static String? price(String? value) {
    final v = Fmt.parsePrice(value ?? '');
    if (v == null) return 'Enter a price, e.g. 12,500,000';
    if (v < 1000) return 'Price looks too low';
    if (v > 1e11) return 'Price looks too high';
    return null;
  }

  static String? positiveNumber(String? value, [String field = 'Value']) {
    final v = double.tryParse((value ?? '').replaceAll(',', '').trim());
    if (v == null || v <= 0) return '$field must be a number above 0';
    return null;
  }
}
