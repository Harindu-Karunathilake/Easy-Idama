import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/l10n.dart';

import '../../config/app_config.dart';
import '../../core/ui.dart';
import '../../core/validators.dart';
import '../../services/update_service.dart';
import '../../state/preferences_store.dart';
import '../../state/session.dart';
import 'preferences_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.watch<Session>();
    final profile = session.profile;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.settings)),
      body: ListView(
        children: [
          if (session.isSignedIn) ...[
            _header(context, context.l10n.sectionNotifications),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: Text(context.l10n.pushNotifications),
              subtitle: Text(context.l10n.pushNotificationsSubtitle),
              value: profile?.notificationsEnabled ?? true,
              onChanged: profile == null
                  ? null
                  : (v) => session.users.setNotificationsEnabled(session.uid!, v).catchError(showError),
            ),
            if (session.auth.hasPassword) ...[
              _header(context, context.l10n.sectionSecurity),
              ListTile(
                leading: const Icon(Icons.lock_reset_rounded),
                title: Text(context.l10n.changePassword),
                onTap: () => showDialog<void>(context: context, builder: (_) => const _ChangePasswordDialog()),
              ),
            ],
          ],
          _header(context, context.l10n.language),
          const _LanguagePicker(),
          _header(context, context.l10n.sectionPersonalisation),
          ListTile(
            leading: const Icon(Icons.tune_rounded),
            title: Text(context.l10n.yourInterests),
            subtitle: Text(context.l10n.yourInterestsSubtitle),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PreferencesScreen())),
          ),
          _header(context, context.l10n.sectionApp),
          ListTile(
            leading: const Icon(Icons.system_update_outlined),
            title: Text(context.l10n.checkForUpdates),
            onTap: () async {
              showSnack('Checking for updates…');
              await UpdateService.instance.checkOnLaunch(manual: true);
            },
          ),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snap) => ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: Text(context.l10n.version),
              subtitle: Text(snap.hasData ? '${snap.data!.version} (${snap.data!.buildNumber})' : '…'),
            ),
          ),
          _header(context, context.l10n.sectionLegal),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(context.l10n.privacyPolicy),
            trailing: const Icon(Icons.open_in_new_rounded, size: 18),
            onTap: () => _open(AppConfig.privacyPolicyUrl),
          ),
          ListTile(
            leading: const Icon(Icons.gavel_outlined),
            title: Text(context.l10n.termsOfService),
            trailing: const Icon(Icons.open_in_new_rounded, size: 18),
            onTap: () => _open(AppConfig.termsUrl),
          ),
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: Text(context.l10n.openSourceLicences),
            onTap: () => showLicensePage(context: context, applicationName: AppConfig.appName),
          ),
          if (session.isSignedIn) ...[
            _header(context, context.l10n.sectionDanger),
            ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: theme.colorScheme.error),
              title: Text(context.l10n.deleteAccount, style: TextStyle(color: theme.colorScheme.error)),
              subtitle: Text(context.l10n.deleteAccountSubtitle),
              onTap: () => showDialog<void>(context: context, builder: (_) => const _DeleteAccountDialog()),
            ),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = context.watch<PreferencesStore>();
    final current = store.languageCode;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.languageSubtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(context.l10n.languageSystem),
                selected: current == null,
                onSelected: (_) => store.setLanguage(null),
              ),
              for (final (code, name) in appLanguages)
                ChoiceChip(label: Text(name), selected: current == code, onSelected: (_) => store.setLanguage(code)),
            ],
          ),
          if (Localizations.localeOf(context).languageCode != 'en') ...[
            const SizedBox(height: 8),
            Text(
              context.l10n.translationNote,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<Session>().auth.changePassword(current: _current.text, next: _next.text);
      showSnack('Password changed.');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.changePassword),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _current,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
              validator: (v) => (v ?? '').isEmpty ? 'Enter your current password' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _next,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
              validator: Validators.password,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
          onPressed: _busy ? null : _submit,
          child: const Text('Change'),
        ),
      ],
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await context.read<Session>().auth.deleteAccount(_password.text);
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      showSnack('Your account has been deleted.');
    } catch (e) {
      showError(e);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasPassword = context.read<Session>().auth.hasPassword;
    final ready = hasPassword ? _password.text.isNotEmpty : _password.text.trim().toUpperCase() == 'DELETE';
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This permanently deletes your profile, all your listings with their photos and documents, '
            'your saved listings and notifications. Your messages will show as from a deleted user. '
            'This cannot be undone.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            obscureText: hasPassword,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: hasPassword ? 'Enter your password to confirm' : 'Type DELETE to confirm',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: scheme.error, minimumSize: const Size(64, 40)),
          onPressed: _busy || !ready ? null : _delete,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Delete forever'),
        ),
      ],
    );
  }
}
