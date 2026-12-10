import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/ui.dart';
import '../services/favorites_service.dart';
import 'session.dart';

/// Saved listings for the signed-in user, kept in Firestore so they survive
/// reinstalls and sync across devices.
class FavoritesStore extends ChangeNotifier {
  FavoritesStore({FavoritesService? service}) : _service = service ?? FavoritesService();

  final FavoritesService _service;
  StreamSubscription<List<String>>? _sub;
  String? _uid;
  List<String> _ids = const [];

  List<String> get ids => _ids;
  bool contains(String listingId) => _ids.contains(listingId);

  /// Wired to [Session] with a ChangeNotifierProxyProvider.
  void bind(Session session) {
    final uid = session.uid;
    if (uid == _uid) return;
    _uid = uid;
    _sub?.cancel();
    _ids = const [];
    if (uid != null) {
      _sub = _service.watchIds(uid).listen((ids) {
        _ids = ids;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  Future<void> toggle(String listingId) async {
    final uid = _uid;
    if (uid == null) return;
    final wasSaved = contains(listingId);
    // Optimistic update so the heart reacts instantly.
    _ids = wasSaved ? (_ids.where((i) => i != listingId).toList()) : [listingId, ..._ids];
    notifyListeners();
    try {
      if (wasSaved) {
        await _service.remove(uid, listingId);
      } else {
        await _service.add(uid, listingId);
        showSnack('Saved to your favourites');
      }
    } catch (e) {
      showError(e);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
