import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../models/app_notification.dart';
import '../screens/admin/admin_reports_screen.dart';
import '../screens/admin/listing_review_screen.dart';
import '../screens/admin/verification_queue_screen.dart';
import '../screens/chat/chat_screen.dart';
import '../screens/listing/listing_detail_screen.dart';
import 'user_service.dart';
import '../screens/deed_check/deed_checks_screen.dart';
import '../screens/wanted/wanted_screen.dart';
import '../screens/agent/agent_tools_screen.dart';

/// Push notifications (FCM) and the in-app notification inbox.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _db = FirebaseFirestore.instance;
  StreamSubscription<String>? _tokenSub;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: true,
      sound: true,
    );
    FirebaseMessaging.onMessage.listen(_onForeground);
    FirebaseMessaging.onMessageOpenedApp.listen((m) => open(m.data));
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => open(initial.data));
    }
  }

  /// Shows the system notification prompt (Android 13+/iOS). Used during
  /// onboarding; the device token is saved once the user signs in.
  Future<bool> requestPermission() async {
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
      return false;
    }
  }

  /// Asks for permission (Android 13+/iOS) and stores this device's token.
  Future<void> registerUser(String uid, UserService users) async {
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // FCM registration tokens are what the Cloud Functions send to. The newer
      // register()/onRegistered API returns installation IDs instead, which
      // would need a backend change, so the token API stays for now.
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await users.saveDeviceToken(uid, token);
      await _tokenSub?.cancel();
      // ignore: deprecated_member_use
      _tokenSub = FirebaseMessaging.instance.onTokenRefresh.listen((t) => users.saveDeviceToken(uid, t));
    } catch (e) {
      debugPrint('Push registration failed: $e');
    }
  }

  Future<void> unregister() async {
    await _tokenSub?.cancel();
    _tokenSub = null;
  }

  void _onForeground(RemoteMessage message) {
    final n = message.notification;
    if (n == null) return;
    // Don't interrupt the conversation the user is already looking at.
    if (message.data['type'] == 'chat' && ChatScreen.openChatId == message.data['chatId']) return;
    final messenger = scaffoldMessengerKey.currentState;
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text([n.title, n.body].whereType<String>().join(': ')),
        action: SnackBarAction(label: 'View', onPressed: () => open(message.data)),
      ),
    );
  }

  /// Opens the screen a notification refers to.
  static void open(Map<String, dynamic> data) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;
    final type = data['type']?.toString() ?? '';
    final listingId = data['listingId']?.toString();
    final chatId = data['chatId']?.toString();

    if (type == 'chat' && chatId != null) {
      navigator.push(MaterialPageRoute(builder: (_) => ChatScreen(chatId: chatId)));
    } else if (type == 'admin_listing') {
      navigator.push(MaterialPageRoute(builder: (_) => const ListingReviewScreen()));
    } else if (type == 'admin_verification') {
      navigator.push(MaterialPageRoute(builder: (_) => const VerificationQueueScreen()));
    } else if (type == 'admin_report') {
      navigator.push(MaterialPageRoute(builder: (_) => const AdminReportsScreen()));
    } else if (type == 'admin_deed_check') {
      navigator.push(MaterialPageRoute(builder: (_) => const DeedChecksScreen(admin: true)));
    } else if (type == 'deed_check') {
      navigator.push(MaterialPageRoute(builder: (_) => const DeedChecksScreen()));
    } else if (type == 'wanted_match') {
      navigator.push(MaterialPageRoute(builder: (_) => const WantedScreen()));
    } else if (type == 'credits_added' || type == 'agency_added') {
      navigator.push(MaterialPageRoute(builder: (_) => const AgentToolsScreen()));
    } else if (listingId != null) {
      navigator.push(MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: listingId)));
    }
  }

  CollectionReference<Map<String, dynamic>> _inbox(String uid) =>
      _db.collection('Users').doc(uid).collection('notifications');

  Stream<List<AppNotification>> watch(String uid) =>
      _inbox(uid)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots()
          .map((s) => s.docs.map(AppNotification.fromDoc).toList());

  Stream<int> watchUnreadCount(String uid) =>
      _inbox(uid).where('read', isEqualTo: false).limit(99).snapshots().map((s) => s.size);

  Future<void> markRead(String uid, String id) => _inbox(uid).doc(id).update({'read': true});

  Future<void> markAllRead(String uid) async {
    final unread = await _inbox(uid).where('read', isEqualTo: false).get();
    final batch = _db.batch();
    for (final doc in unread.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
  }

  Future<void> delete(String uid, String id) => _inbox(uid).doc(id).delete();
}
