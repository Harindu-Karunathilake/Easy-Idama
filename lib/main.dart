import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'config/emulators.dart';
import 'firebase_options.dart';
import 'services/analytics.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (useEmulators) {
    await connectToEmulators();
  } else {
    await _activateAppCheck();
  }
  await _setUpReporting(collect: kReleaseMode && !useEmulators);

  final prefs = await SharedPreferences.getInstance();
  runApp(EasyIdamaApp(prefs: prefs));
}

/// App Check proves requests come from the real app. It only blocks traffic
/// once enforcement is switched on in the Firebase console.
Future<void> _activateAppCheck() async {
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kReleaseMode
          ? const AndroidPlayIntegrityProvider()
          : const AndroidDebugProvider(),
      providerApple: kReleaseMode
          ? const AppleAppAttestWithDeviceCheckFallbackProvider()
          : const AppleDebugProvider(),
    );
  } catch (e) {
    debugPrint('App Check not active: $e');
  }
}

/// Crash reports (Crashlytics) and feature usage (Analytics), only from
/// release builds talking to the real project.
Future<void> _setUpReporting({required bool collect}) async {
  try {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(collect);
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(collect);
  } catch (e) {
    debugPrint('Reporting not active: $e');
  }
  Analytics.enabled = collect;
  if (!collect) return;
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
}
