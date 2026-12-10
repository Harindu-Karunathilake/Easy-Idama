import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import 'admin_documents.dart';

/// Paid verification requests: check the documents, then grant or reject.
class VerificationQueueScreen extends StatefulWidget {
  const VerificationQueueScreen({super.key});

  @override
  State<VerificationQueueScreen> createState() => _VerificationQueueScreenState();
}

class _VerificationQueueScreenState extends State<VerificationQueueScreen> {
  final _service = ListingService();
  late final Stream<List<Listing>> _queue = _service.watchVerificationQueue();

  Future<void> _grant(Listing l) async {
    final ok = await confirm(
      context,
      title: 'Grant the Verified badge?',
      message: 'Confirm the deed and survey plan match "${l.title}" and the seller.',
      confirmLabel: 'Verify',
    );
    if (!ok || !mounted) return;
    try {
      await _service.grantVerification(l.id, context.read<Session>().uid!);
      showSnack('Listing verified.');
    } catch (e) {
      showError(e);
    }
  }

  Future<void> _reject(Listing l) async {
    final note = await promptText(
      context,
      title: 'Why could it not be verified?',
      hint: 'The seller will see this',
      suggestions: const [
        'Deed is unreadable',
        'Owner name does not match',
        'Survey plan does not match the listing',
        'Documents appear altered',
      ],
      confirmLabel: 'Reject',
    );
    if (note == null || !mounted) return;
    try {
      await _service.rejectVerification(l.id, context.read<Session>().uid!, note);
      showSnack('Verification rejected. Remember to refund the fee in PayHere if appropriate.');
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verification requests')),
      body: StreamBuilder<List<Listing>>(
        stream: _queue,
        builder: (context, snap) {
          if (snap.hasError) return const ErrorState();
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!;
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.verified_outlined,
              title: 'No requests waiting',
              message: 'Paid verification requests appear here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 28),
            itemBuilder: (context, i) {
              final l = items[i];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListingTile(listing: l, showFavorite: false),
                  const SizedBox(height: 6),
                  ListingDocumentsRow(listingId: l.id),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                          onPressed: () => _reject(l),
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                          onPressed: () => _grant(l),
                          icon: const Icon(Icons.verified_rounded),
                          label: const Text('Verify'),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
