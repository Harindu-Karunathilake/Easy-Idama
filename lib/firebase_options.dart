// Firebase configuration for project easy-idama-1234.
//
// LAUNCH: the Android app id below was registered for the old package name
// (com.example.mad). Register "lk.easyidama.app" in the Firebase console
// (Project settings > Your apps > Add app), then regenerate this file with:
//   dart pub global activate flutterfire_cli
//   flutterfire configure --project=easy-idama-1234 --platforms=android,ios
// Push notifications and App Check need the new registration.
//
// These values identify the project; they are not secrets. Access is
// protected by firestore.rules, storage.rules and App Check.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  DefaultFirebaseOptions._();

  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'Firebase is not configured for $defaultTargetPlatform yet. '
          'Run `flutterfire configure` (see the comment at the top of this file).',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAv-ixINvy84G_agSe2WsZ53dEZpMcCbQ8',
    appId: '1:687025568382:android:bbafdb91dff967f247b62f',
    messagingSenderId: '687025568382',
    projectId: 'easy-idama-1234',
    storageBucket: 'easy-idama-1234.firebasestorage.app',
  );
}
