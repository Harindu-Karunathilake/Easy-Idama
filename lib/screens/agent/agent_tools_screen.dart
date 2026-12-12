import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/csv.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../l10n/l10n.dart';
import '../../models/market.dart';
import '../../models/public_profile.dart';
import '../../services/growth_service.dart';
import '../../services/market_service.dart';
import '../../services/payment_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../account/edit_profile_screen.dart';

/// Tools for agents: prepaid boost credits, spreadsheet upload and teams.
class AgentToolsScreen extends StatelessWidget {
  const AgentToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isAgent = context.select<Session, bool>((s) => s.profile?.isAgent == true);
    return Scaffold(
      appBar: AppBar(title: const Text('Agent tools')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          if (!isAgent)
            Card(
              child: ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Turn on your agent profile'),
                subtitle: const Text('Bulk upload and teams are for agents. Add your agency in Edit profile.'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen())),
              ),
            ),
          const _CreditsCard(),
          if (isAgent) const _BulkUploadCard(),
          if (isAgent) const _TeamCard(),
        ],
      ),
    );
  }
}

class _CreditsCard extends StatefulWidget {
  const _CreditsCard();

  @override
  State<_CreditsCard> createState() => _CreditsCardState();
}

class _CreditsCardState extends State<_CreditsCard> {
  final _payments = PaymentService();
  late final Future<List<CreditPack>> _packs = _payments.creditPacks();
  bool _paying = false;

  Future<void> _buy(CreditPack pack) async {
    setState(() => _paying = true);
    try {
      final outcome = await _payments.payForCredits(pack.credits);
      switch (outcome.result) {
        case PaymentResult.completed:
          showSnack('Payment received. ${pack.credits} credits will be added within a minute.');
        case PaymentResult.dismissed:
          showSnack('Payment cancelled. You have not been charged.');
        case PaymentResult.failed:
          showSnack(outcome.message ?? 'The payment did not go through.', error: true);
      }
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final credits = context.select<Session, int>((s) => s.profile?.boostCredits ?? 0);
    return _Section(
      icon: Icons.bolt_rounded,
      title: context.l10n.boostCredits,
      trailing: Text('$credits left', style: theme.textTheme.titleSmall),
      children: [
        const Text(
          'Buy boosts in advance at a lower price. One credit features a listing for 7 days. '
          'Use them from Boost on any of your live listings.',
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<CreditPack>>(
          future: _packs,
          builder: (context, snap) {
            final packs = snap.data ?? CreditPack.defaults;
            return Column(
              children: [
                for (final p in packs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${p.credits} credits'),
                    subtitle: Text('${Fmt.price(p.priceLkr / p.credits)} per boost'),
                    trailing: FilledButton.tonal(
                      onPressed: _paying ? null : () => _buy(p),
                      child: Text(Fmt.price(p.priceLkr)),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BulkUploadCard extends StatefulWidget {
  const _BulkUploadCard();

  @override
  State<_BulkUploadCard> createState() => _BulkUploadCardState();
}

class _BulkUploadCardState extends State<_BulkUploadCard> {
  bool _busy = false;
  List<String> _errors = const [];

  Future<void> _pick() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'CSV',
          extensions: ['csv'],
          mimeTypes: ['text/csv', 'text/comma-separated-values', 'application/vnd.ms-excel'],
        ),
      ],
    );
    if (file == null || !mounted) return;
    final records = csvRecords(await file.readAsString());
    if (records.isEmpty) {
      showSnack('No rows found. The first row must be the column names.', error: true);
      return;
    }
    if (records.length > 50) {
      showSnack('Upload up to 50 listings at a time.', error: true);
      return;
    }
    if (!mounted) return;
    final ok = await confirm(
      context,
      title: 'Upload ${records.length} listings?',
      message: 'They go to review like any new listing and appear once approved.',
      confirmLabel: 'Upload',
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      final (created, errors) = await MarketService().bulkCreate(records);
      setState(() => _errors = errors);
      showSnack('$created listings sent for review.${errors.isEmpty ? '' : ' ${errors.length} rows had problems.'}');
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Section(
      icon: Icons.upload_file_rounded,
      title: context.l10n.bulkUpload,
      children: [
        const Text('Save your spreadsheet as CSV with these columns in the first row:'),
        const SizedBox(height: 6),
        SelectableText(
          bulkUploadColumns.join(', '),
          style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
        ),
        const SizedBox(height: 6),
        Text(
          'category: Land, House, Apartment or Commercial. purpose: sale, rent or lease (rent is per month). '
          'unit: perches, acres or sqft. photos: one or more https:// links separated by |.',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _busy ? null : _pick,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.folder_open_rounded),
          label: const Text('Choose CSV file'),
        ),
        for (final e in _errors)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(e, style: TextStyle(color: theme.colorScheme.error)),
          ),
      ],
    );
  }
}

class _TeamCard extends StatelessWidget {
  const _TeamCard();

  Future<void> _create(BuildContext context) async {
    final name = await promptText(context, title: 'Agency name', confirmLabel: 'Create team');
    if (name == null) return;
    try {
      await MarketService().createAgency(name);
      showSnack('Team created. Add your agents by email.');
    } catch (e) {
      showError(e);
    }
  }

  Future<void> _add(BuildContext context) async {
    final email = await promptText(
      context,
      title: 'Add an agent',
      hint: 'The email they signed up with',
      confirmLabel: 'Add',
    );
    if (email == null) return;
    try {
      await MarketService().addAgencyMember(email);
      showSnack('Added to your team.');
    } catch (e) {
      showError(e);
    }
  }

  Future<void> _remove(BuildContext context, String uid, String name, {required bool self}) async {
    final ok = await confirm(
      context,
      title: self ? 'Leave the team?' : 'Remove $name?',
      message: 'Their listings stay theirs.',
      confirmLabel: self ? 'Leave' : 'Remove',
      destructive: true,
    );
    if (!ok) return;
    try {
      await MarketService().removeAgencyMember(uid);
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final agencyId = session.profile?.agencyId;
    if (agencyId == null) {
      return _Section(
        icon: Icons.groups_outlined,
        title: context.l10n.agencyTeam,
        children: [
          const Text('Run an agency? Create a team, add your agents, and see everyone\'s listings in one place.'),
          const SizedBox(height: 10),
          FilledButton.tonal(onPressed: () => _create(context), child: const Text('Create a team')),
        ],
      );
    }
    return StreamBuilder<Agency?>(
      stream: MarketService().watchAgency(agencyId),
      builder: (context, snap) {
        final agency = snap.data;
        if (agency == null) return const SizedBox.shrink();
        final owner = agency.ownerId == session.uid;
        return _Section(
          icon: Icons.groups_outlined,
          title: agency.name,
          trailing: Text('${agency.memberIds.length} agents'),
          children: [
            for (final uid in agency.memberIds)
              StreamBuilder<PublicProfile?>(
                stream: GrowthService().watchProfile(uid),
                builder: (context, p) {
                  final name = p.data?.name ?? 'Agent';
                  final self = uid == session.uid;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: UserAvatar(name: name, photoUrl: p.data?.photoUrl, radius: 18),
                    title: Text(self ? '$name (you)' : name),
                    subtitle: Text(uid == agency.ownerId ? 'Owner' : 'Agent'),
                    trailing: (owner && !self) || (self && !owner)
                        ? IconButton(
                            tooltip: self ? 'Leave' : 'Remove',
                            icon: const Icon(Icons.person_remove_outlined),
                            onPressed: () => _remove(context, uid, name, self: self),
                          )
                        : null,
                  );
                },
              ),
            if (owner)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _add(context),
                  icon: const Icon(Icons.person_add_alt_rounded),
                  label: const Text('Add an agent'),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.children, this.trailing});

  final IconData icon;
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }
}
