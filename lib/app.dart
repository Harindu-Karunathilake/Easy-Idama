import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/app_config.dart';
import 'core/theme.dart';
import 'core/ui.dart';
import 'l10n/l10n.dart';
import 'l10n/language_sync.dart';
import 'screens/auth/sign_in_screen.dart';
import 'screens/auth/sign_up_screen.dart';
import 'screens/listing/listing_detail_screen.dart';
import 'screens/shell/main_shell.dart';
import 'screens/startup/onboarding_screen.dart';
import 'services/notification_service.dart';
import 'services/update_service.dart';
import 'state/compare_store.dart';
import 'state/favorites_store.dart';
import 'state/preferences_store.dart';
import 'state/session.dart';

class EasyIdamaApp extends StatelessWidget {
  const EasyIdamaApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => Session()..start()),
        ChangeNotifierProvider(create: (_) => PreferencesStore(prefs)),
        ChangeNotifierProvider(create: (_) => CompareStore(prefs)),
        ChangeNotifierProxyProvider<Session, FavoritesStore>(
          create: (_) => FavoritesStore(),
          update: (_, session, favorites) => favorites!..bind(session),
        ),
      ],
      child: Consumer<PreferencesStore>(
        builder: (context, store, _) => MaterialApp(
          title: AppConfig.appName,
          locale: store.languageCode == null ? null : Locale(store.languageCode!),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          ],
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          scaffoldMessengerKey: scaffoldMessengerKey,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.system,
          // Screens without an app bar (Home, onboarding) still need status bar
          // icons that contrast with the background in light and dark mode.
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
                : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
            child: LanguageSync(child: child!),
          ),
          home: const StartupGate(),
          // Share links (https://…/l/<id> and easyidama://app/l/<id>) arrive
          // as the route "/l/<id>" and open that listing.
          onGenerateRoute: (settings) {
            final id = AppConfig.listingIdFromPath(settings.name);
            if (id == null) return null;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => ListingDetailScreen(listingId: id),
            );
          },
          onUnknownRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text("This link doesn't point to a listing.")),
            ),
          ),
        ),
      ),
    );
  }
}

/// First launch shows onboarding; afterwards the app opens on Home.
/// Browsing needs no account.
class StartupGate extends StatefulWidget {
  const StartupGate({super.key});

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  late bool _seen = context.read<PreferencesStore>().onboardingSeen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.init();
      UpdateService.instance.checkOnLaunch();
    });
  }

  Future<void> _finishOnboarding(OnboardingResult result) async {
    final store = context.read<PreferencesStore>();
    await store.save(intent: result.intent, categories: result.categories, districts: result.districts);
    await store.markOnboardingSeen();
    if (!mounted) return;
    setState(() => _seen = true);
    // Open the account screen on top of Home, so backing out lands there.
    final Widget? next = switch (result.exit) {
      OnboardingExit.signUp => const SignUpScreen(),
      OnboardingExit.signIn => const SignInScreen(),
      OnboardingExit.guest => null,
    };
    if (next != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => navigatorKey.currentState?.push(MaterialPageRoute<bool>(builder: (_) => next)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: _seen
          ? const MainShell(key: ValueKey('shell'))
          : OnboardingScreen(
              key: const ValueKey('onboarding'),
              onFinished: _finishOnboarding,
              requestNotifications: NotificationService.instance.requestPermission,
            ),
    );
  }
}
