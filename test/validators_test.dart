import 'package:easy_idama/core/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('email', () {
    expect(Validators.email('kamal@example.lk'), isNull);
    expect(Validators.email(''), isNotNull);
    expect(Validators.email('kamal@'), isNotNull);
    expect(Validators.email('kamal.example.lk'), isNotNull);
  });

  test('password needs 8+ chars with letters and digits', () {
    expect(Validators.password('abc12345'), isNull);
    expect(Validators.password('abc123'), isNotNull);
    expect(Validators.password('abcdefgh'), isNotNull);
    expect(Validators.password('12345678'), isNotNull);
  });

  test('Sri Lankan phone numbers', () {
    expect(Validators.phone('0771234567'), isNull);
    expect(Validators.phone('077 123 4567'), isNull);
    expect(Validators.phone('+94771234567'), isNull);
    expect(Validators.phone(''), isNull, reason: 'optional by default');
    expect(Validators.phone('', optional: false), isNotNull);
    expect(Validators.phone('12345'), isNotNull);
    expect(Validators.phone('+9477123456'), isNotNull);
  });

  test('normalizePhone stores +94 numbers', () {
    expect(Validators.normalizePhone('077 123-4567'), '+94771234567');
    expect(Validators.normalizePhone('+94771234567'), '+94771234567');
    expect(Validators.normalizePhone(''), '');
  });

  test('listing fields', () {
    expect(Validators.title('Land in Kandy'), isNull);
    expect(Validators.title('ab'), isNotNull);
    expect(Validators.description('Too short'), isNotNull);
    expect(Validators.description('A quiet 20 perch block close to town.'), isNull);
    expect(Validators.price('12.5M'), isNull);
    expect(Validators.price('500'), isNotNull);
    expect(Validators.price('nothing'), isNotNull);
    expect(Validators.positiveNumber('10'), isNull);
    expect(Validators.positiveNumber('0'), isNotNull);
  });
}
