import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_config.dart';
import '../../core/theme.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faqs = [
    (
      'How do I list my land?',
      'Tap Sell, add photos, price, size and location, then submit. Our team reviews every listing, '
          'usually within a day, and we notify you when it is live.',
    ),
    (
      'Why is my listing "In review"?',
      'New listings and edited listings are checked by our team to keep out fake and duplicate ads. '
          'If something needs fixing we tell you what to change.',
    ),
    (
      'What does the Verified badge mean?',
      'The seller paid a one-time fee and our team checked that the deed and survey plan they uploaded '
          'match the listing. It is a helpful signal, not a legal title search.',
    ),
    (
      'Who can see my deed and survey plan?',
      'Only you and the Easy Idama review team. They are never shown to buyers.',
    ),
    (
      'Is it free to list?',
      'Yes. Listing, searching and chatting are free. Only the optional Verified badge has a fee.',
    ),
    (
      'How do I remove a listing?',
      'Account > My listings, then tap the menu on the listing. Mark it as sold to keep it as a record, '
          'or delete it to remove it completely.',
    ),
    (
      'Someone asked me for money before a visit. What should I do?',
      'Do not pay. Report the user from the chat menu and block them. Genuine sellers do not ask for '
          'advance payments to hold a property.',
    ),
  ];

  static const _guide = [
    (Icons.description_outlined, 'Check the deed',
        'Ask for a copy of the title deed and confirm the seller\'s name matches their NIC.'),
    (Icons.account_balance_outlined, 'Search at the Land Registry',
        'Have a notary or lawyer search the folio at the relevant Land Registry to trace the chain of '
            'ownership (usually 30 years) and spot mortgages or seizures.'),
    (Icons.map_outlined, 'Match the survey plan',
        'Make sure the survey plan matches the boundaries on the ground. A licensed surveyor can confirm.'),
    (Icons.apartment_outlined, 'Check approvals',
        'Get a street line and non-vesting certificate from the local authority, and check for '
            'building restrictions or reservations.'),
    (Icons.handshake_outlined, 'Sign with a notary',
        'The deed of transfer must be written and attested by a notary public and registered at the '
            'Land Registry. Pay stamp duty as required.'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Help and buying guide')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text('Buying land in Sri Lanka', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          for (final (i, step) in _guide.indexed)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text('${i + 1}', style: TextStyle(color: theme.colorScheme.onPrimaryContainer)),
                ),
                title: Text(step.$2),
                subtitle: Text(step.$3),
                isThreeLine: true,
              ),
            ),
          Card(
            color: AppColors.warning.withValues(alpha: 0.08),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'This guide is general information, not legal advice. Always use a qualified notary or '
                'lawyer for a property purchase.',
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Frequently asked questions', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (q, a) in _faqs)
                  ExpansionTile(
                    title: Text(q, style: theme.textTheme.bodyLarge),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(a, style: theme.textTheme.bodyMedium?.copyWith(height: 1.5))],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.tonalIcon(
            onPressed: () => launchUrl(
              Uri(scheme: 'mailto', path: AppConfig.supportEmail, query: 'subject=Easy Idama support'),
            ),
            icon: const Icon(Icons.mail_outline_rounded),
            label: const Text('Contact support'),
          ),
        ],
      ),
    );
  }
}
