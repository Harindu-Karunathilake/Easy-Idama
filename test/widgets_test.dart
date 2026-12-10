import 'package:easy_idama/core/theme.dart';
import 'package:easy_idama/screens/startup/onboarding_screen.dart';
import 'package:easy_idama/state/preferences_store.dart';
import 'package:easy_idama/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) => MaterialApp(theme: AppTheme.light(), home: child);

void main() {
  Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('onboarding collects intent and interests', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    OnboardingResult? result;
    var askedForNotifications = false;
    await tester.pumpWidget(_wrap(OnboardingScreen(
      onFinished: (r) async => result = r,
      requestNotifications: () async => askedForNotifications = true,
    )));

    expect(find.text('Find land that fits'), findsOneWidget);
    await tapAndSettle(tester, find.text('Next'));
    expect(find.text('Buy with confidence'), findsOneWidget);
    await tapAndSettle(tester, find.text('Next'));
    await tapAndSettle(tester, find.text('Get started'));

    // Continue stays disabled until an answer is picked.
    expect(find.text('What brings you to Easy Idama?'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue')).onPressed, isNull);
    await tapAndSettle(tester, find.text('Buy land or a home'));
    await tapAndSettle(tester, find.text('Continue'));

    await tapAndSettle(tester, find.widgetWithText(FilterChip, 'Land'));
    await tapAndSettle(tester, find.widgetWithText(FilterChip, 'Kandy'));
    await tapAndSettle(tester, find.text('Continue'));

    await tapAndSettle(tester, find.text('Turn on notifications'));
    expect(askedForNotifications, isTrue);

    await tapAndSettle(tester, find.text('Create a free account'));
    expect(result!.exit, OnboardingExit.signUp);
    expect(result!.intent, UserIntent.buy);
    expect(result!.categories, {'Land'});
    expect(result!.districts, {'Kandy'});
  });

  testWidgets('skip goes straight to the account choice', (tester) async {
    OnboardingResult? result;
    await tester.pumpWidget(_wrap(OnboardingScreen(onFinished: (r) async => result = r)));
    await tapAndSettle(tester, find.text('Skip'));
    expect(find.text("You're all set"), findsOneWidget);
    await tapAndSettle(tester, find.text('Browse as guest'));
    expect(result!.exit, OnboardingExit.guest);
    expect(result!.intent, isNull);
    expect(result!.categories, isEmpty);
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
