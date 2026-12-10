import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../state/session.dart';

/// Asks the user to confirm their email. Checks automatically every few
/// seconds and pops with true once verified.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key, this.justSignedUp = false});

  final bool justSignedUp;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  Timer? _poll;
  Timer? _cooldownTimer;
  int _cooldown = 0;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    if (widget.justSignedUp) _startCooldown();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _check(silent: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    setState(() => _cooldown = 60);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _check({bool silent = false}) async {
    if (_checking) return;
    _checking = true;
    try {
      final verified = await context.read<Session>().refreshVerification();
      if (!mounted) return;
      if (verified) {
        _poll?.cancel();
        showSnack('Email verified. Welcome to Easy Idama!');
        Navigator.pop(context, true);
      } else if (!silent) {
        showSnack("We haven't seen the confirmation yet. Open the link in the email, then try again.");
      }
    } catch (e) {
      if (!silent) showError(e);
    } finally {
      _checking = false;
    }
  }

  Future<void> _resend() async {
    try {
      await context.read<Session>().auth.sendVerificationEmail();
      showSnack('Verification email sent.');
      _startCooldown();
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = context.watch<Session>().user?.email ?? 'your email';
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.page, 16, AppSpacing.page, AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.mark_email_unread_outlined, size: 76, color: theme.colorScheme.primary),
              const SizedBox(height: 24),
              Text(
                'Confirm your email',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Text(
                'We sent a link to $email. Open it to activate your account. '
                'You need a confirmed email to post listings and message sellers.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
              const SizedBox(height: 32),
              FilledButton(onPressed: () => _check(), child: const Text("I've confirmed my email")),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _cooldown > 0 ? null : _resend,
                child: Text(_cooldown > 0 ? 'Resend email in ${_cooldown}s' : 'Resend email'),
              ),
              const SizedBox(height: 12),
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("I'll do this later")),
            ],
          ),
        ),
      ),
    );
  }
}
