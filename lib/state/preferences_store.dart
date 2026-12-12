import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Why someone uses the app, asked during onboarding.
enum UserIntent {
  buy,
  sell,
  explore;

  static UserIntent? parse(String? raw) => UserIntent.values.where((i) => i.name == raw).firstOrNull;
}

/// Onboarding answers, kept on the device so they work for guests too.
class PreferencesStore extends ChangeNotifier {
  PreferencesStore(this._prefs);

  // Same key as the first onboarding version, so nobody sees it twice.
  static const _seenKey = 'onboardingSeen';
  static const _intentKey = 'prefs.intent';
  static const _categoriesKey = 'prefs.categories';
  static const _districtsKey = 'prefs.districts';
  static const _sellBannerKey = 'prefs.sellBannerDismissed';
  static const _languageKey = 'prefs.language';

  final SharedPreferences _prefs;

  bool get onboardingSeen => _prefs.getBool(_seenKey) ?? false;
  UserIntent? get intent => UserIntent.parse(_prefs.getString(_intentKey));
  Set<String> get categories => {...?_prefs.getStringList(_categoriesKey)};
  Set<String> get districts => {...?_prefs.getStringList(_districtsKey)};
  bool get sellBannerDismissed => _prefs.getBool(_sellBannerKey) ?? false;

  /// 'en', 'si' or 'ta'; null follows the phone's language.
  String? get languageCode => _prefs.getString(_languageKey);

  Future<void> setLanguage(String? code) async {
    if (code == null) {
      await _prefs.remove(_languageKey);
    } else {
      await _prefs.setString(_languageKey, code);
    }
    notifyListeners();
  }

  bool get hasInterests => categories.isNotEmpty || districts.isNotEmpty;

  /// Changes whenever the interests change (used to reload recommendations).
  String get interestsKey => '${(categories.toList()..sort()).join(',')}|${(districts.toList()..sort()).join(',')}';

  Future<void> save({
    required UserIntent? intent,
    required Set<String> categories,
    required Set<String> districts,
  }) async {
    if (intent == null) {
      await _prefs.remove(_intentKey);
    } else {
      await _prefs.setString(_intentKey, intent.name);
    }
    await _prefs.setStringList(_categoriesKey, categories.toList());
    await _prefs.setStringList(_districtsKey, districts.toList());
    notifyListeners();
  }

  Future<void> markOnboardingSeen() async {
    await _prefs.setBool(_seenKey, true);
    notifyListeners();
  }

  Future<void> dismissSellBanner() async {
    await _prefs.setBool(_sellBannerKey, true);
    notifyListeners();
  }
}
