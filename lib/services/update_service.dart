import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../core/ui.dart';

/// Semantic version plus Android build number, e.g. "v1.2.3+7".
@immutable
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch, [this.build = 0]);

  final int major;
  final int minor;
  final int patch;
  final int build;

  static AppVersion? tryParse(String? raw) {
    if (raw == null) return null;
    final match = RegExp(r'(\d+)\.(\d+)(?:\.(\d+))?(?:\+(\d+))?').firstMatch(raw.trim());
    if (match == null) return null;
    return AppVersion(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.tryParse(match.group(3) ?? '') ?? 0,
      int.tryParse(match.group(4) ?? '') ?? 0,
    );
  }

  @override
  int compareTo(AppVersion other) {
    for (final pair in [
      [major, other.major],
      [minor, other.minor],
      [patch, other.patch],
    ]) {
      if (pair[0] != pair[1]) return pair[0].compareTo(pair[1]);
    }
    // Build only matters when both sides carry one.
    if (build > 0 && other.build > 0) return build.compareTo(other.build);
    return 0;
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) => other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch${build > 0 ? '+$build' : ''}';
}

/// A published GitHub release that is newer than this install.
class ReleaseInfo {
  const ReleaseInfo({
    required this.version,
    required this.notes,
    required this.pageUrl,
    this.apkUrl,
  });

  final AppVersion version;
  final String notes;
  final String pageUrl;
  final String? apkUrl;

  /// Picks the universal APK attached by .github/workflows/release.yml.
  static ReleaseInfo? fromGitHubJson(Map<String, dynamic> json) {
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final version = AppVersion.tryParse(json['tag_name'] as String?);
    if (version == null) return null;
    String? apk;
    for (final asset in (json['assets'] as List? ?? const [])) {
      if (asset is Map && (asset['name'] as String? ?? '').toLowerCase().endsWith('.apk')) {
        apk = asset['browser_download_url'] as String?;
        break;
      }
    }
    return ReleaseInfo(
      version: version,
      notes: (json['body'] as String? ?? '').trim(),
      pageUrl: (json['html_url'] as String?) ?? AppConfig.githubReleasesPage,
      apkUrl: apk,
    );
  }
}

/// Keeps installs current:
///  * Play Store installs use Google Play's in-app update (the only update
///    route Play allows for apps it distributes).
///  * APK installs check the latest GitHub release and offer the new APK.
///  * config/public.minSupportedBuild forces updates off broken versions.
class UpdateService {
  UpdateService._();
  static final instance = UpdateService._();

  static const _skipKey = 'update.skippedVersion';
  static const _lastCheckKey = 'update.lastCheckMs';
  static const _checkEvery = Duration(hours: 6);

  bool _running = false;

  Future<void> checkOnLaunch({bool manual = false}) async {
    if (_running || kIsWeb || !Platform.isAndroid && !Platform.isIOS) return;
    _running = true;
    try {
      final info = await PackageInfo.fromPlatform();
      final current = AppVersion.tryParse('${info.version}+${info.buildNumber}') ??
          const AppVersion(0, 0, 0);
      final minBuild = await _minSupportedBuild();
      final forced = minBuild > 0 && current.build > 0 && current.build < minBuild;

      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getInt(_lastCheckKey) ?? 0;
      final due = DateTime.now().millisecondsSinceEpoch - last > _checkEvery.inMilliseconds;
      if (!manual && !forced && !due) return;
      await prefs.setInt(_lastCheckKey, DateTime.now().millisecondsSinceEpoch);

      if (Platform.isAndroid && info.installerStore == 'com.android.vending') {
        await _playUpdate(forced: forced, manual: manual);
        return;
      }
      if (Platform.isAndroid) {
        final release = await _latestGitHubRelease();
        // The APK is attached a few minutes after the release is published;
        // until then only a forced update points at the release page.
        if (release != null && release.version > current && (release.apkUrl != null || forced)) {
          final skipped = prefs.getString(_skipKey);
          if (forced || manual || skipped != release.version.toString()) {
            await _showReleaseDialog(release, forced: forced, prefs: prefs);
          }
          return;
        }
      }
      if (forced) {
        await _showForcedWithoutUpdate();
      } else if (manual) {
        showSnack("You're on the latest version (${info.version}).");
      }
    } catch (e) {
      debugPrint('Update check failed: $e');
      if (manual) showSnack("Couldn't check for updates. Try again later.", error: true);
    } finally {
      _running = false;
    }
  }

  Future<int> _minSupportedBuild() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('config').doc('public').get();
      final v = snap.data()?['minSupportedBuild'];
      return v is num ? v.toInt() : 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _playUpdate({required bool forced, required bool manual}) async {
    final update = await InAppUpdate.checkForUpdate();
    if (update.updateAvailability != UpdateAvailability.updateAvailable) {
      if (manual) showSnack("You're on the latest version.");
      return;
    }
    if (forced && update.immediateUpdateAllowed) {
      await InAppUpdate.performImmediateUpdate();
    } else if (update.flexibleUpdateAllowed) {
      final result = await InAppUpdate.startFlexibleUpdate();
      if (result == AppUpdateResult.success) {
        await InAppUpdate.completeFlexibleUpdate();
      }
    } else if (update.immediateUpdateAllowed) {
      await InAppUpdate.performImmediateUpdate();
    }
  }

  Future<ReleaseInfo?> _latestGitHubRelease() async {
    final response = await http.get(
      Uri.parse('https://api.github.com/repos/${AppConfig.githubRepo}/releases/latest'),
      headers: const {'Accept': 'application/vnd.github+json', 'User-Agent': 'EasyIdama-App'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return null;
    return ReleaseInfo.fromGitHubJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> _showReleaseDialog(
    ReleaseInfo release, {
    required bool forced,
    required SharedPreferences prefs,
  }) async {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: !forced,
      builder: (context) => PopScope(
        canPop: !forced,
        child: AlertDialog(
          icon: const Icon(Icons.system_update_rounded, size: 36),
          title: Text(forced ? 'Update required' : 'Update available'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  forced
                      ? 'This version of Easy Idama is no longer supported. Install version ${release.version} to continue.'
                      : 'Easy Idama ${release.version} is ready to install.',
                ),
                if (release.notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text("What's new", style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(release.notes, style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
          actions: [
            if (!forced)
              TextButton(
                onPressed: () {
                  prefs.setString(_skipKey, release.version.toString());
                  Navigator.pop(context);
                },
                child: const Text('Later'),
              ),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
              icon: const Icon(Icons.download_rounded),
              label: const Text('Update'),
              onPressed: () {
                launchUrl(
                  Uri.parse(release.apkUrl ?? release.pageUrl),
                  mode: LaunchMode.externalApplication,
                );
                if (!forced) Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showForcedWithoutUpdate() async {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Update required'),
          content: const Text(
            'This version of Easy Idama is no longer supported. Please install the latest version.',
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
              onPressed: () => launchUrl(
                Uri.parse(Platform.isIOS && AppConfig.appStoreUrl != null
                    ? AppConfig.appStoreUrl!
                    : AppConfig.playStoreUrl),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('Get the update'),
            ),
          ],
        ),
      ),
    );
  }
}
