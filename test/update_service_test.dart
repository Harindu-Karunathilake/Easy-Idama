import 'package:easy_idama/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppVersion', () {
    test('parses tags and pubspec versions', () {
      expect(AppVersion.tryParse('v1.2.3').toString(), '1.2.3');
      expect(AppVersion.tryParse('1.2.3+45')!.build, 45);
      expect(AppVersion.tryParse('2.0')!.patch, 0);
      expect(AppVersion.tryParse('release-candidate'), isNull);
      expect(AppVersion.tryParse(null), isNull);
    });

    test('compares semantically, not as text', () {
      expect(AppVersion.tryParse('1.10.0')! > AppVersion.tryParse('1.9.9')!, isTrue);
      expect(AppVersion.tryParse('2.0.0')! > AppVersion.tryParse('1.99.99')!, isTrue);
      expect(AppVersion.tryParse('1.0.0')! > AppVersion.tryParse('1.0.0')!, isFalse);
    });

    test('build number only counts when both sides have one', () {
      expect(AppVersion.tryParse('1.0.0+2')! > AppVersion.tryParse('1.0.0+1')!, isTrue);
      // A release tag has no build: same version means no update.
      expect(AppVersion.tryParse('v1.0.0')! > AppVersion.tryParse('1.0.0+10000')!, isFalse);
    });
  });

  group('ReleaseInfo.fromGitHubJson', () {
    Map<String, dynamic> release({bool prerelease = false, bool draft = false, List<Map<String, dynamic>>? assets}) => {
          'tag_name': 'v1.3.0',
          'body': '  Faster search\n',
          'html_url': 'https://github.com/o/r/releases/tag/v1.3.0',
          'prerelease': prerelease,
          'draft': draft,
          'assets': assets ??
              [
                {'name': 'easy-idama-v1.3.0.aab', 'browser_download_url': 'https://x/app.aab'},
                {'name': 'easy-idama-v1.3.0.apk', 'browser_download_url': 'https://x/app.apk'},
              ],
        };

    test('picks the APK asset', () {
      final r = ReleaseInfo.fromGitHubJson(release())!;
      expect(r.version.toString(), '1.3.0');
      expect(r.apkUrl, 'https://x/app.apk');
      expect(r.notes, 'Faster search');
    });

    test('ignores drafts and pre-releases', () {
      expect(ReleaseInfo.fromGitHubJson(release(prerelease: true)), isNull);
      expect(ReleaseInfo.fromGitHubJson(release(draft: true)), isNull);
    });

    test('release without an APK yet has no download link', () {
      expect(ReleaseInfo.fromGitHubJson(release(assets: []))!.apkUrl, isNull);
    });
  });
}
