import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/ui.dart';
import '../../l10n/l10n.dart';
import '../../models/market.dart';
import '../../services/market_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../listing/listing_detail_screen.dart';

/// Document checks the user booked, or (for admins) every check to manage.
class DeedChecksScreen extends StatelessWidget {
  const DeedChecksScreen({super.key, this.admin = false});

  final bool admin;

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid);
    final service = MarketService();
    final stream = admin ? service.watchAllDeedChecks() : service.watchMyDeedChecks(uid ?? '');
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.deedChecks)),
      body: StreamBuilder<List<DeedCheck>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return const ErrorState();
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final checks = snap.data!;
          if (checks.isEmpty) {
            return const EmptyState(
              icon: Icons.fact_check_outlined,
              title: 'No document checks yet',
              message: 'Book one from any listing page before you pay an advance.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: checks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _CheckTile(check: checks[i], admin: admin),
          );
        },
      ),
    );
  }
}

class _CheckTile extends StatelessWidget {
  const _CheckTile({required this.check, required this.admin});

  final DeedCheck check;
  final bool admin;

  Future<void> _manage(BuildContext context) async {
    final lawyer = TextEditingController(text: check.lawyerName);
    final report = TextEditingController(text: check.report);
    var status = check.status;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(check.listingName),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (check.note.isNotEmpty) Text('Buyer note: ${check.note}'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [
                    for (final s in DeedCheck.statuses) DropdownMenuItem(value: s, child: Text(DeedCheck.labelFor(s))),
                  ],
                  onChanged: (v) => setState(() => status = v ?? status),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: lawyer,
                  decoration: const InputDecoration(labelText: 'Lawyer'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: report,
                  minLines: 2,
                  maxLines: 6,
                  decoration: const InputDecoration(labelText: 'Report for the buyer'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved != true) return;
    try {
      await MarketService().updateDeedCheck(
        check.id,
        status: status,
        lawyerName: lawyer.text.trim(),
        report: report.text.trim(),
      );
      showSnack('Saved. The buyer is notified when the status changes.');
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        title: Text(check.listingName.isEmpty ? 'Listing' : check.listingName),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${check.statusLabel} · ${Fmt.date(check.createdAt)}'),
            if (check.lawyerName?.isNotEmpty ?? false) Text('Lawyer: ${check.lawyerName}'),
            if (check.report?.isNotEmpty ?? false)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(check.report!, style: theme.textTheme.bodyMedium),
              ),
          ],
        ),
        isThreeLine: true,
        trailing: admin ? const Icon(Icons.edit_outlined) : const Icon(Icons.chevron_right_rounded),
        onTap: () => admin
            ? _manage(context)
            : Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: check.listingId)),
              ),
      ),
    );
  }
}
