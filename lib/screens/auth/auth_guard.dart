import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/session.dart';
import 'sign_in_screen.dart';
import 'verify_email_screen.dart';

/// Makes sure someone is signed in (and, if [verified], has confirmed their
/// email) before an action. Returns true when it's OK to continue.
Future<bool> requireAccount(
  BuildContext context, {
  String? reason,
  bool verified = false,
}) async {
  var session = context.read<Session>();
  if (!session.isSignedIn) {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => SignInScreen(reason: reason)),
    );
    if (ok != true || !context.mounted) return false;
    session = context.read<Session>();
  }
  if (verified && !session.emailVerified) {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const VerifyEmailScreen()),
    );
    return ok == true;
  }
  return session.isSignedIn;
}
