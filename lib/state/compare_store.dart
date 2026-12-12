import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Up to [max] listings picked for side-by-side comparison. Kept on the
/// device, so it works signed out too.
class CompareStore extends ChangeNotifier {
  CompareStore(this._prefs);

  static const max = 3;
  static const _key = 'compare.ids';

  final SharedPreferences _prefs;

  List<String> get ids => _prefs.getStringList(_key) ?? const [];
  bool contains(String id) => ids.contains(id);
  bool get isFull => ids.length >= max;

  /// Adds or removes a listing. Returns false when the list is already full.
  bool toggle(String id) {
    final current = [...ids];
    if (current.contains(id)) {
      current.remove(id);
    } else {
      if (current.length >= max) return false;
      current.add(id);
    }
    _prefs.setStringList(_key, current);
    notifyListeners();
    return true;
  }

  void remove(String id) {
    if (!contains(id)) return;
    _prefs.setStringList(_key, ids.where((i) => i != id).toList());
    notifyListeners();
  }

  void clear() {
    _prefs.remove(_key);
    notifyListeners();
  }
}
