import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// Product analytics: which features people use, not who they are. Off in
/// debug builds and against the emulators (see main.dart). Never throws.
class Analytics {
  Analytics._();

  static bool enabled = false;

  static Future<void> log(String name, [Map<String, Object>? params]) async {
    if (!enabled) return;
    try {
      await FirebaseAnalytics.instance.logEvent(name: name, parameters: params);
    } catch (e) {
      debugPrint('analytics: $e');
    }
  }

  static Future<void> setUser(String? uid) async {
    if (!enabled) return;
    try {
      await FirebaseAnalytics.instance.setUserId(id: uid);
    } catch (_) {}
  }

  static Future<void> viewListing(String id, String category, String district) =>
      log('view_item', {'item_id': id, 'item_category': category, 'district': district});
  static Future<void> search(String query, {String? category, String? district}) => log('search', {
        'search_term': query,
        'category': ?category,
        'district': ?district,
      });
}
