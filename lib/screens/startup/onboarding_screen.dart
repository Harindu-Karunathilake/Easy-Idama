import 'package:material_ui/material_ui.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../state/preferences_store.dart';
import 'preference_pickers.dart';
import '../../core/theme.dart';

/// How the user left onboarding.
enum OnboardingExit { signUp, signIn, guest }

class OnboardingResult {
  const OnboardingResult({
    required this.exit,
    this.intent,
    this.categories = const {},
    this.districts = const {},
  });

  final OnboardingExit exit;
  final UserIntent? intent;
  final Set<String> categories;
  final Set<String> districts;
}

class _Slide {
  const _Slide(this.image, this.title, this.body);
  final String image;
  final String title;
  final String body;
}

const _slides = [
  _Slide(
    'assets/onboard1.jpg',
    'Find land that fits',
    'Search by district, price and size, or browse the map to see exactly where each property is.',
  ),
  _Slide(
    'assets/onboard2.jpg',
    'Buy with confidence',
    'Every listing is reviewed before it goes live, and verified listings have had their deeds checked by our team.',
  ),
  _Slide(
    'assets/onboard3.jpg',
    'Talk to sellers directly',
    'Chat in the app, request a viewing, and keep every conversation in one place.',
  ),
];

/// First-launch flow: intro slides, then a few quick questions that
/// personalise the app, notification permission, and an account choice.
/// Every question can be skipped.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinished, this.requestNotifications});

  final Future<void> Function(OnboardingResult result) onFinished;

  /// Shows the system permission prompt. Null skips the prompt (tests).
  final Future<bool> Function()? requestNotifications;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _intentPage = 3;
  static const _interestsPage = 4;
  static const _notificationsPage = 5;
  static const _accountPage = 6;
  static const _pageCount = 7;

  final _controller = PageController();
  int _index = 0;
  bool _finishing = false;

  UserIntent? _intent;
  Set<String> _categories = const {};
  Set<String> _districts = const {};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    _controller.animateToPage(page, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  void _next() => _goTo(_index + 1);

  Future<void> _enableNotifications() async {
    final request = widget.requestNotifications;
    if (request != null) await request();
    if (mounted) _next();
  }

  Future<void> _finish(OnboardingExit exit) async {
    if (_finishing) return;
    setState(() => _finishing = true);
    try {
      await widget.onFinished(OnboardingResult(
        exit: exit,
        intent: _intent,
        categories: _categories,
        districts: _districts,
      ));
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSlides = _index < _intentPage;
    return Scaffold(
      // The illustrations are drawn on white, so the page matches them.
      backgroundColor: theme.brightness == Brightness.light ? Colors.white : theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: _index > 0
                        ? IconButton(
                            tooltip: 'Back',
                            onPressed: () => _goTo(_index - 1),
                            icon: const Icon(Icons.arrow_back_rounded),
                          )
                        : null,
                  ),
                  Expanded(
                    child: Center(
                      child: SmoothPageIndicator(
                        controller: _controller,
                        count: _pageCount,
                        effect: ExpandingDotsEffect(
                          dotHeight: 7,
                          dotWidth: 7,
                          expansionFactor: 3,
                          activeDotColor: theme.colorScheme.primary,
                          dotColor: theme.colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: _index < _accountPage
                        ? TextButton(onPressed: () => _goTo(_accountPage), child: const Text('Skip'))
                        : null,
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                // Swipe through the intro; the questions move with buttons.
                physics: onSlides ? const PageScrollPhysics() : const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  for (final s in _slides) _SlidePage(slide: s),
                  _QuestionPage(
                    title: 'What brings you to Easy Idama?',
                    subtitle: "We'll tailor what you see. You can change this any time in Settings.",
                    child: IntentPicker(value: _intent, onChanged: (v) => setState(() => _intent = v)),
                  ),
                  _QuestionPage(
                    title: _intent == UserIntent.sell ? 'What are you selling, and where?' : 'What are you looking for?',
                    subtitle: _intent == UserIntent.sell
                        ? "We'll show you similar listings so you can price yours well."
                        : "We'll put matching listings first on your home screen.",
                    child: InterestsPicker(
                      categories: _categories,
                      districts: _districts,
                      onChanged: (c, d) => setState(() {
                        _categories = c;
                        _districts = d;
                      }),
                    ),
                  ),
                  _InfoPage(
                    icon: Icons.notifications_active_outlined,
                    title: "Don't miss a reply",
                    points: [
                      _intent == UserIntent.sell
                          ? 'Messages and viewing requests from buyers'
                          : 'Replies from sellers and viewing confirmations',
                      'When your listing is approved or verified',
                      'Important updates about your account',
                    ],
                    footnote: 'No marketing messages. Turn them off any time in Settings.',
                  ),
                  const _AccountPage(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.page, 12, AppSpacing.page, 16),
              child: _buttons(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buttons() {
    Widget primary(String label, VoidCallback? onPressed) =>
        SizedBox(width: double.infinity, child: FilledButton(onPressed: onPressed, child: Text(label)));
    Widget secondary(String label, VoidCallback? onPressed) =>
        SizedBox(width: double.infinity, height: 48, child: TextButton(onPressed: onPressed, child: Text(label)));

    switch (_index) {
      case _intentPage:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          primary('Continue', _intent == null ? null : _next),
          secondary('Skip this question', _next),
        ]);
      case _interestsPage:
        final picked = _categories.isNotEmpty || _districts.isNotEmpty;
        return Column(mainAxisSize: MainAxisSize.min, children: [
          primary('Continue', picked ? _next : null),
          secondary('Skip this question', _next),
        ]);
      case _notificationsPage:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          primary('Turn on notifications', _enableNotifications),
          secondary('Not now', _next),
        ]);
      case _accountPage:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          primary('Create a free account', _finishing ? null : () => _finish(OnboardingExit.signUp)),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _finishing ? null : () => _finish(OnboardingExit.signIn),
              child: const Text('I already have an account'),
            ),
          ),
          secondary('Browse as guest', _finishing ? null : () => _finish(OnboardingExit.guest)),
        ]);
      default:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          primary(_index == _intentPage - 1 ? 'Get started' : 'Next', _next),
          // Same height as the question pages so the slides don't jump.
          const SizedBox(height: 48),
        ]);
    }
  }
}

class _SlidePage extends StatelessWidget {
  const _SlidePage({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              child: Image.asset(slide.image, fit: BoxFit.cover, width: double.infinity),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Text(
            slide.body,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _QuestionPage extends StatelessWidget {
  const _QuestionPage({required this.title, required this.subtitle, required this.child});

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.page, 8, AppSpacing.page, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 24),
          child,
        ],
      ),
    );
  }
}

class _InfoPage extends StatelessWidget {
  const _InfoPage({required this.icon, required this.title, required this.points, required this.footnote});

  final IconData icon;
  final String title;
  final List<String> points;
  final String footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _CenteredScroll(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
            child: Icon(icon, size: 52, color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 28),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 20),
          for (final p in points)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary, size: 22),
                  const SizedBox(width: 12),
                  Expanded(child: Text(p, style: theme.textTheme.bodyLarge)),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            footnote,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _AccountPage extends StatelessWidget {
  const _AccountPage();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _CenteredScroll(
      child: Column(
        children: [
          Image.asset('assets/wordmark.png', height: 52, fit: BoxFit.contain),
          const SizedBox(height: 28),
          Text(
            "You're all set",
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Text(
            'Create a free account to save listings, chat with sellers and list your own property. '
            'Or look around first: browsing needs no account.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.45),
          ),
        ],
      ),
    );
  }
}

/// Scrolls when the content is taller than the page, otherwise centres it.
class _CenteredScroll extends StatelessWidget {
  const _CenteredScroll({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page, vertical: AppSpacing.lg),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - AppSpacing.lg * 2),
          child: Center(child: child),
        ),
      ),
    );
  }
}
