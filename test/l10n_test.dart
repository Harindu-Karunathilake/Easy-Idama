import 'package:easy_idama/l10n/l10n.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (code, home) in [('en', 'Home'), ('si', 'මුල් පිටුව'), ('ta', 'முகப்பு')]) {
    testWidgets('app strings and Material widgets load in $code', (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: Locale(code),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(title: Text(context.l10n.navHome)),
            body: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ),
      ));
      expect(find.text(home), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  test('every language offered in Settings is supported', () {
    final supported = AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet();
    for (final (code, _) in appLanguages) {
      expect(supported, contains(code));
    }
  });
}
