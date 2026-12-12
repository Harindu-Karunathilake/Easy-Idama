import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/session.dart';

/// Saves the app's current language on the signed-in user's profile, so
/// push notifications from Cloud Functions arrive in the same language.
class LanguageSync extends StatefulWidget {
  const LanguageSync({super.key, required this.child});

  final Widget child;

  @override
  State<LanguageSync> createState() => _LanguageSyncState();
}

class _LanguageSyncState extends State<LanguageSync> {
  String? _synced;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.watch<Session>();
    final uid = session.uid;
    final code = Localizations.localeOf(context).languageCode;
    final key = '$uid|$code';
    if (uid == null || session.profile == null || key == _synced) return;
    _synced = key;
    if (session.profile!.language != code) {
      session.users.setLanguage(uid, code).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
