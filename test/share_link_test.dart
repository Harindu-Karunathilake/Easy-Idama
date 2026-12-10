import 'package:easy_idama/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('share links point at the hosting site', () {
    expect(AppConfig.listingShareUrl('abc123'), '${AppConfig.shareBaseUrl}/l/abc123');
  });

  test('deep link paths resolve to a listing id', () {
    expect(AppConfig.listingIdFromPath('/l/abc_123-X'), 'abc_123-X');
    expect(AppConfig.listingIdFromPath('/l/abc/'), 'abc');
    expect(AppConfig.listingIdFromPath('/l/'), isNull);
    expect(AppConfig.listingIdFromPath('/l/../x'), isNull);
    expect(AppConfig.listingIdFromPath('/'), isNull);
    expect(AppConfig.listingIdFromPath(null), isNull);
  });
}
