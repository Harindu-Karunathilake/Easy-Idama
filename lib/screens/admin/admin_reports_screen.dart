import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/ui.dart';
import '../../services/admin_service.dart';
import '../../services/listing_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../listing/listing_detail_screen.dart';

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  final _admin = AdminService();
  late final Stream<List<Report>> _reports = _admin.watchOpenReports();

  Future<void> _resolve(Report r, String resolution, {bool removeListing = false}) async {
    final admin = context.read<Session>().uid!;
    if (removeListing) {
      final ok = await confirm(
        context,
        title: 'Remove this listing?',
        message: 'The listing and its files are deleted permanently.',
        confirmLabel: 'Remove',
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    await runWithProgress(context, () async {
      if (removeListing && r.listingId != null) await ListingService().delete(r.listingId!);
      await _admin.resolveReport(r.id, admin, resolution);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: StreamBuilder<List<Report>>(
        stream: _reports,
        builder: (context, snap) {
          if (snap.hasError) return const ErrorState();
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!;
          if (items.isEmpty) {
            return const EmptyState(icon: Icons.flag_outlined, title: 'No open reports');
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final r = items[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(r.type == 'user' ? Icons.person_off_outlined : Icons.home_work_outlined,
                              color: theme.colorScheme.error),
                          const SizedBox(width: 8),
                          Text(r.type == 'user' ? 'User report' : 'Listing report', style: theme.textTheme.titleSmall),
                          const Spacer(),
                          Text(Fmt.relative(r.createdAt), style: theme.textTheme.bodySmall),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(r.reason),
                      const SizedBox(height: 4),
                      Text(
                        'Reported user: ${r.targetUserId ?? '–'}',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (r.listingId != null)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: r.listingId!)),
                              ),
                              child: const Text('View listing'),
                            ),
                          if (r.listingId != null)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 40),
                                foregroundColor: theme.colorScheme.error,
                              ),
                              onPressed: () => _resolve(r, 'listing_removed', removeListing: true),
                              child: const Text('Remove listing'),
                            ),
                          FilledButton.tonal(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                            onPressed: () => _resolve(r, 'dismissed'),
                            child: const Text('Dismiss'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
