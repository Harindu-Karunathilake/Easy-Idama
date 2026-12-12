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
  Future<void> signUp({required String name, required String email, required String password}) async {
    final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    final user = cred.user!;
    await user.updateDisplayName(name.trim());
    await _users.ensureProfile(user, name: name);
    await user.sendEmailVerification();
  }

  /// Texts a code to [phoneNumber] (E.164, e.g. +94771234567). On Android the
  /// code may be read automatically, in which case [onAutoVerified] runs and
  /// the user is already signed in.
  Future<void> sendPhoneCode({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(Object error) onError,
    required void Function() onAutoVerified,
    int? resendToken,
  }) {
    return _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      forceResendingToken: resendToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (credential) async {
        try {
          await _signInWithPhone(credential);
          onAutoVerified();
        } catch (e) {
          onError(e);
        }
      },
      verificationFailed: onError,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  /// Signs in with the SMS code. Returns true for a brand-new account.
  Future<bool> confirmPhoneCode(String verificationId, String code) =>
      _signInWithPhone(PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code.trim()));

  Future<bool> _signInWithPhone(PhoneAuthCredential credential) async {
    final result = await _auth.signInWithCredential(credential);
    final user = result.user!;
    await _users.ensureProfile(user);
    return result.additionalUserInfo?.isNewUser ?? false;
  }

  /// Phone-number accounts have no password.
  bool get hasPassword =>
      _auth.currentUser?.providerData.any((p) => p.providerId == EmailAuthProvider.PROVIDER_ID) ?? false;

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
    await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email!, password: password));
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
  /// Phone-number accounts have no password to re-enter.
  Future<void> deleteAccount(String password) async {
    if (hasPassword) await reauthenticate(password);
    await FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion)
        .httpsCallable('deleteMyAccount')
        .call<Map<String, dynamic>>();
    await _auth.signOut();
  }
}
