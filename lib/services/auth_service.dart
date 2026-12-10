import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/app_config.dart';
import 'user_service.dart';

class AuthService {
  AuthService({FirebaseAuth? auth, UserService? users})
      : _auth = auth ?? FirebaseAuth.instance,
        _users = users ?? UserService();

  final FirebaseAuth _auth;
  final UserService _users;

  User? get currentUser => _auth.currentUser;

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  }

  /// Creates the account, its profile document, and sends a verification email.
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user!;
    await user.updateDisplayName(name.trim());
    await _users.ensureProfile(user, name: name);
    await user.sendEmailVerification();
  }

  Future<void> sendVerificationEmail() async {
    await _auth.currentUser?.sendEmailVerification();
  }

  /// Refreshes the user so emailVerified is up to date. Returns its value.
  Future<bool> reloadAndCheckVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    final refreshed = _auth.currentUser;
    if (refreshed?.emailVerified ?? false) {
      // New ID token so security rules see email_verified = true.
      await refreshed!.getIdToken(true);
      return true;
    }
    return false;
  }

  Future<void> sendPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> reauthenticate(String password) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) return;
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: password),
    );
  }

  Future<void> changePassword({required String current, required String next}) async {
    await reauthenticate(current);
    await _auth.currentUser!.updatePassword(next);
  }

  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await _users.removeCurrentDeviceToken(uid);
    }
    await _auth.signOut();
  }

  /// Deletes listings, files, profile and the login itself (server-side).
  Future<void> deleteAccount(String password) async {
    await reauthenticate(password);
    await FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion)
        .httpsCallable('deleteMyAccount')
        .call<Map<String, dynamic>>();
    await _auth.signOut();
  }
}
