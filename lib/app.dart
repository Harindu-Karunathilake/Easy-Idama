import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/app_config.dart';
import 'core/theme.dart';
import 'core/ui.dart';
import 'screens/shell/main_shell.dart';
import 'screens/startup/onboarding_screen.dart';
import 'services/notification_service.dart';
import 'services/update_service.dart';
import 'state/favorites_store.dart';
import 'state/session.dart';

const onboardingSeenKey = 'onboardingSeen';

class EasyIdamaApp extends StatelessWidget {
  const EasyIdamaApp({super.key, required this.onboardingSeen});

  final bool onboardingSeen;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => Session()..start()),
        ChangeNotifierProxyProvider<Session, FavoritesStore>(
          create: (_) => FavoritesStore(),
          update: (_, session, favorites) => favorites!..bind(session),
        ),
      ],
      child: MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        scaffoldMessengerKey: scaffoldMessengerKey,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: StartupGate(onboardingSeen: onboardingSeen),
      ),
    );
  }
}

/// First launch shows onboarding; afterwards the app opens on Home.
/// Browsing needs no account.
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.onboardingSeen});

  final bool onboardingSeen;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  late bool _seen = widget.onboardingSeen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.init();
      UpdateService.instance.checkOnLaunch();
    });
  }

  Future<void> _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(onboardingSeenKey, true);
    if (mounted) setState(() => _seen = true);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: _seen
          ? const MainShell(key: ValueKey('shell'))
          : OnboardingScreen(key: const ValueKey('onboarding'), onFinished: _finishOnboarding),
    );
  }
}
