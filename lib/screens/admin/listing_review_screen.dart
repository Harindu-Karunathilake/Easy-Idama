import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../core/ui.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import 'admin_documents.dart';

const _rejectReasons = [
  'Photos are unclear or not of the property',
  'Price or size looks wrong',
  'Description is too short or misleading',
  'Duplicate of another listing',
  'Contact details in photos or title',
  'Not a property for sale',
];

/// Approve or reject listings waiting for review.
class ListingReviewScreen extends StatefulWidget {
  const ListingReviewScreen({super.key});

  @override
  State<ListingReviewScreen> createState() => _ListingReviewScreenState();
}

class _ListingReviewScreenState extends State<ListingReviewScreen> {
  final _service = ListingService();
  late final Stream<List<Listing>> _pending = _service.watchByStatus('pending');

  Future<void> _approve(Listing l) async {
    final admin = context.read<Session>().uid!;
    try {
      await _service.approve(l.id, admin);
      showSnack('"${l.title}" is now live.');
    } catch (e) {
      showError(e);
    }
  }

  Future<void> _reject(Listing l) async {
    final reason = await promptText(
      context,
      title: 'What needs to change?',
      hint: 'The seller will see this',
      suggestions: _rejectReasons,
      confirmLabel: 'Send back',
    );
    if (reason == null || !mounted) return;
    try {
      await _service.reject(l.id, context.read<Session>().uid!, reason);
      showSnack('Sent back to the seller.');
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Review listings')),
      body: StreamBuilder<List<Listing>>(
        stream: _pending,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState(message: friendlyError(snap.error!));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!;
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.task_alt_rounded,
              title: 'All caught up',
              message: 'New and edited listings will appear here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final l = items[i];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListingTile(listing: l, showFavorite: false),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'By ${l.ownerName.isEmpty ? l.ownerId : l.ownerName}'
                          '${l.updatedAt != null ? ' · ${Fmt.relative(l.updatedAt)}' : ''}'
                          '${l.contactPhone != null ? ' · ${l.contactPhone}' : ''}',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        ListingDocumentsRow(listingId: l.id),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                                onPressed: () => _reject(l),
                                icon: const Icon(Icons.undo_rounded),
                                label: const Text('Send back'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                                onPressed: () => _approve(l),
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('Approve'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 24),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
