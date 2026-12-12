import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/errors.dart';
import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../state/session.dart';
import 'sign_in_screen.dart';

/// Sign in or sign up with a Sri Lankan mobile number and an SMS code.
/// New accounts are asked for their name. Pops `true` once signed in.
class PhoneSignInScreen extends StatefulWidget {
  const PhoneSignInScreen({super.key});

  @override
  State<PhoneSignInScreen> createState() => _PhoneSignInScreenState();
}

enum _Step { phone, code, name }

class _PhoneSignInScreenState extends State<PhoneSignInScreen> {
  final _phoneForm = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _name = TextEditingController();
  _Step _step = _Step.phone;
  String? _verificationId;
  int? _resendToken;
  bool _busy = false;
  String? _error;
  int _resendIn = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  String get _e164 => Validators.normalizePhone(_phone.text);

  Future<void> _sendCode({bool resend = false}) async {
    if (!resend && !_phoneForm.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    await context.read<Session>().auth.sendPhoneCode(
      phoneNumber: _e164,
      resendToken: resend ? _resendToken : null,
      onCodeSent: (id, token) {
        if (!mounted) return;
        setState(() {
          _verificationId = id;
          _resendToken = token;
          _step = _Step.code;
          _busy = false;
        });
        _startResendTimer();
      },
      onError: (e) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = friendlyError(e);
        });
      },
      onAutoVerified: _afterSignIn,
    );
  }

  void _startResendTimer() {
    _timer?.cancel();
    setState(() => _resendIn = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _resendIn <= 1) {
        t.cancel();
        if (mounted) setState(() => _resendIn = 0);
        return;
      }
      setState(() => _resendIn--);
    });
  }

  Future<void> _confirmCode() async {
    if (_code.text.trim().length < 6 || _verificationId == null) {
      setState(() => _error = 'Enter the 6-digit code from the SMS.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Session>().auth.confirmPhoneCode(_verificationId!, _code.text);
      await _afterSignIn();
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// New phone accounts have no name yet; ask for one.
  Future<void> _afterSignIn() async {
    if (!mounted) return;
    final user = context.read<Session>().auth.currentUser;
    if ((user?.displayName ?? '').trim().isEmpty) {
      setState(() {
        _step = _Step.name;
        _busy = false;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  Future<void> _saveName() async {
    final error = Validators.name(_name.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = context.read<Session>();
      await session.users.updateProfile(session.uid!, name: _name.text, phone: _e164);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (title, subtitle) = switch (_step) {
      _Step.phone => ('Continue with your phone', "We'll text you a 6-digit code. Standard SMS rates may apply."),
      _Step.code => ('Enter the code', 'Sent to ${_phone.text.trim()}.'),
      _Step.name => ('What should we call you?', 'Sellers and buyers see this name when you chat.'),
    };
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.page, 0, AppSpacing.page, AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeader(title: title, subtitle: subtitle),
              if (_step == _Step.phone)
                Form(
                  key: _phoneForm,
                  child: TextFormField(
                    controller: _phone,
                    autofocus: true,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    decoration: const InputDecoration(
                      labelText: 'Mobile number',
                      hintText: '07X XXX XXXX',
                      prefixIcon: Icon(Icons.phone_iphone_rounded),
                    ),
                    validator: (v) => Validators.phone(v, optional: false),
                    onFieldSubmitted: (_) => _sendCode(),
                  ),
                ),
              if (_step == _Step.code) ...[
                TextField(
                  controller: _code,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  maxLength: 6,
                  style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 8),
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(hintText: '••••••', counterText: ''),
                  onSubmitted: (_) => _confirmCode(),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: _busy ? null : () => setState(() => _step = _Step.phone),
                      child: const Text('Change number'),
                    ),
                    TextButton(
                      onPressed: _busy || _resendIn > 0 ? null : () => _sendCode(resend: true),
                      child: Text(_resendIn > 0 ? 'Resend in ${_resendIn}s' : 'Resend code'),
                    ),
                  ],
                ),
              ],
              if (_step == _Step.name)
                TextField(
                  controller: _name,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  onSubmitted: (_) => _saveName(),
                ),
              const SizedBox(height: 16),
              if (_error != null) ...[AuthErrorBanner(_error!), const SizedBox(height: 12)],
              FilledButton(
                onPressed: _busy
                    ? null
                    : switch (_step) {
                        _Step.phone => _sendCode,
                        _Step.code => _confirmCode,
                        _Step.name => _saveName,
                      },
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : Text(switch (_step) {
                        _Step.phone => 'Send code',
                        _Step.code => 'Verify',
                        _Step.name => 'Continue',
                      }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
