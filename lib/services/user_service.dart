import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import '../models/app_user.dart';
import 'storage_paths.dart';

class UserService {
  UserService({FirebaseFirestore? db, FirebaseStorage? storage})
    : _db = db ?? FirebaseFirestore.instance,
      _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> _doc(String uid) => _db.collection('Users').doc(uid);

  Stream<AppUser?> watch(String uid) => _doc(uid).snapshots().map((s) => s.exists ? AppUser.fromDoc(s) : null);

  /// Creates the profile if it doesn't exist yet (new sign-ups, and accounts
  /// from before profiles existed). Safe to call more than once.
  Future<void> ensureProfile(User user, {String? name}) async {
    final ref = _doc(user.uid);
    final snap = await ref.get();
    final wantedName = (name ?? user.displayName ?? '').trim();
    if (!snap.exists) {
      try {
        await ref.set({
          'uid': user.uid,
          'name': wantedName.isNotEmpty ? wantedName : (user.email?.split('@').first ?? 'EasyIdama user'),
          'email': user.email ?? '',
          'role': 'user',
          'status': 'active',
          'notificationsEnabled': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return;
      } on FirebaseException catch (e) {
        // Another call created it first; fall through and fix the name.
        if (e.code != 'permission-denied') rethrow;
      }
    }
    if (wantedName.isNotEmpty && snap.data()?['name'] != wantedName) {
      await ref.update({'name': wantedName, 'updatedAt': FieldValue.serverTimestamp()});
    }
  }

  Future<void> updateProfile(
    String uid, {
    required String name,
    String? phone,
    bool? isAgent,
    String? agencyName,
    String? bio,
  }) async {
    await _doc(uid).update({
      'name': name.trim(),
      'phone': (phone ?? '').trim().isEmpty ? null : phone!.trim(),
      'isAgent': ?isAgent,
      if (agencyName != null) 'agencyName': agencyName.trim(),
      if (bio != null) 'bio': bio.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await FirebaseAuth.instance.currentUser?.updateDisplayName(name.trim());
  }

  Future<String> uploadAvatar(String uid, XFile file) async {
    final ext = StoragePaths.extensionOf(file.name);
    final ref = _storage.ref(StoragePaths.avatar(uid, 'avatar_${DateTime.now().millisecondsSinceEpoch}.$ext'));
    await ref.putFile(File(file.path), SettableMetadata(contentType: StoragePaths.contentTypeFor(file.name)));
    final url = await ref.getDownloadURL();
    await _doc(uid).update({'profileImageUrl': url, 'updatedAt': FieldValue.serverTimestamp()});
    return url;
  }

  /// Language for push notifications sent by Cloud Functions.
  Future<void> setLanguage(String uid, String code) async {
    await _doc(uid).update({'language': code});
  }

  Future<void> setNotificationsEnabled(String uid, bool enabled) async {
    await _doc(uid).update({'notificationsEnabled': enabled});
  }

  Future<void> saveDeviceToken(String uid, String token) async {
    await _doc(uid).update({
      'fcmTokens': FieldValue.arrayUnion([token]),
      'lastSeenAt': FieldValue.serverTimestamp(),
    });
  }

  /// Stops pushes to this phone after sign-out.
  Future<void> removeCurrentDeviceToken(String uid) async {
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await _doc(uid).update({
          'fcmTokens': FieldValue.arrayRemove([token]),
        });
      }
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {
      // Signing out must never fail because of push clean-up.
    }
  }
}
