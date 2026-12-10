import 'package:easy_idama/core/theme.dart';
import 'package:easy_idama/screens/startup/onboarding_screen.dart';
import 'package:easy_idama/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) => MaterialApp(theme: AppTheme.light(), home: child);

void main() {
  testWidgets('onboarding walks through every page and finishes', (tester) async {
    var finished = false;
    await tester.pumpWidget(_wrap(OnboardingScreen(onFinished: () async => finished = true)));

    expect(find.text('Find land that fits'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Buy with confidence'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    expect(finished, isTrue);
  });

  testWidgets('empty state shows its action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(_wrap(Scaffold(
      body: EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No matching listings',
        action: TextButton(onPressed: () => tapped = true, child: const Text('Clear filters')),
      ),
    )));
    expect(find.text('No matching listings'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    expect(tapped, isTrue);
  });

  testWidgets('avatar falls back to initials', (tester) async {
    await tester.pumpWidget(_wrap(const Scaffold(body: UserAvatar(name: 'Nimal Perera'))));
    expect(find.text('NP'), findsOneWidget);
  });

  testWidgets('busy button disables itself while running', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_wrap(Scaffold(
      body: BusyButton(
        label: 'Save',
        onPressed: () async {
          calls++;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        },
      ),
    )));
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await tester.pump(const Duration(milliseconds: 150));
    expect(calls, 1);
    expect(find.text('Save'), findsOneWidget);
  });
}
