import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/chat.dart';
import '../services/analytics.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/user_service.dart';

/// Who is signed in, and their profile. Browsing works signed out; actions
/// such as saving, chatting and selling ask the user to sign in.
class Session extends ChangeNotifier {
  Session({FirebaseAuth? auth, UserService? users, AuthService? authService})
    : _auth = auth ?? FirebaseAuth.instance,
      _users = users ?? UserService(),
      _authService = authService ?? AuthService();

  final FirebaseAuth _auth;
  final UserService _users;
  final AuthService _authService;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<AppUser?>? _profileSub;

  User? _user;
  AppUser? _profile;
  bool _ready = false;

  User? get user => _user;
  AppUser? get profile => _profile;
  bool get ready => _ready;
  bool get isSignedIn => _user != null;
  bool get emailVerified => _user?.emailVerified ?? false;

  /// Can post listings and send messages: a confirmed email, or a phone
  /// number Firebase verified by SMS (see verifiedUser() in firestore.rules).
  bool get canPost => emailVerified || (_user?.phoneNumber?.isNotEmpty ?? false);
  bool get isAdmin => _profile?.isAdmin ?? false;
  String? get uid => _user?.uid;

  AuthService get auth => _authService;
  UserService get users => _users;

  ChatParticipant? get asParticipant {
    final u = _user;
    if (u == null) return null;
    return ChatParticipant(
      uid: u.uid,
      name: _profile?.name.isNotEmpty == true
          ? _profile!.name
          : (u.displayName ?? u.email?.split('@').first ?? 'EasyIdama user'),
      photoUrl: _profile?.photoUrl,
    );
  }

  void start() {
    _authSub ??= _auth.userChanges().listen(_onUser);
  }

  Future<void> _onUser(User? user) async {
    final switched = user?.uid != _user?.uid;
    _user = user;
    if (switched) {
      unawaited(Analytics.setUser(user?.uid));
      await _profileSub?.cancel();
      _profile = null;
      if (user == null) {
        await NotificationService.instance.unregister();
        _ready = true;
      } else {
        _profileSub = _users
            .watch(user.uid)
            .listen(
              (profile) async {
                if (profile == null) {
                  // Give sign-up a moment to write the profile itself.
                  await Future<void>.delayed(const Duration(seconds: 2));
                  if (_user?.uid == user.uid && _profile == null) {
                    try {
                      await _users.ensureProfile(user);
                    } catch (e) {
                      debugPrint('ensureProfile failed: $e');
                    }
                  }
                  return;
                }
                _profile = profile;
                _ready = true;
                if (profile.isSuspended) {
                  await signOut();
                  return;
                }
                notifyListeners();
              },
              onError: (Object e) {
                debugPrint('Profile stream error: $e');
                _ready = true;
                notifyListeners();
              },
            );
        unawaited(NotificationService.instance.registerUser(user.uid, _users));
      }
    }
    notifyListeners();
  }

  /// Call after the user verifies their email in another app.
  Future<bool> refreshVerification() async {
    final verified = await _authService.reloadAndCheckVerified();
    _user = _auth.currentUser;
    notifyListeners();
    return verified;
  }

  Future<void> signOut() async {
    await NotificationService.instance.unregister();
    await _authService.signOut();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
