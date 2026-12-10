import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'app_config.dart';

/// Run against the local Firebase emulators instead of the live project:
///
///     flutter run --dart-define=USE_EMULATORS=true
///
/// Only honoured in debug builds, so a release can never point at them.
const useEmulators = kDebugMode && bool.fromEnvironment('USE_EMULATORS');

/// The machine running the emulators. 10.0.2.2 is the host as seen from the
/// Android emulator; pass EMULATOR_HOST for a real phone on the same Wi-Fi.
const emulatorHost = String.fromEnvironment('EMULATOR_HOST', defaultValue: '10.0.2.2');

Future<void> connectToEmulators() async {
  debugPrint('Using Firebase emulators on $emulatorHost');
  await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
  await FirebaseStorage.instance.useStorageEmulator(emulatorHost, 9199);
  FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion).useFunctionsEmulator(emulatorHost, 5001);
}
