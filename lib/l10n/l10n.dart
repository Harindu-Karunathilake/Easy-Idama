import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

extension L10nContext on BuildContext {
  /// Translated strings for the current app language (en, si or ta).
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Languages offered in Settings, in their own script.
const appLanguages = <(String code, String name)>[('en', 'English'), ('si', 'සිංහල'), ('ta', 'தமிழ்')];
