import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../state/session.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import '../auth/auth_guard.dart';
import '../sell/listing_form_screen.dart';
import '../verification/verification_screen.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen> {
  final _service = ListingService();
  late final Stream<List<Listing>> _stream = _service.watchMine(context.read<Session>().uid!);

  Future<void> _newListing() async {
    if (!await requireAccount(context, verified: true)) return;
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ListingFormScreen()));
  }

  Future<void> _onAction(String action, Listing l) async {
    switch (action) {
      case 'edit':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => ListingFormScreen(existing: l)));
      case 'verify':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => VerificationScreen(listingId: l.id)));
      case 'sold':
        final ok = await confirm(
          context,
          title: 'Mark as sold?',
          message: 'Buyers will see it as sold and can no longer contact you about it. This cannot be undone.',
          confirmLabel: 'Mark as sold',
        );
        if (!ok || !mounted) return;
        await runWithProgress(context, () => _service.markSold(l.id));
        showSnack('Congratulations on the sale!');
      case 'delete':
        final ok = await confirm(
          context,
          title: 'Delete this listing?',
          message: 'The listing, its photos and documents will be permanently removed.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!ok || !mounted) return;
        await runWithProgress(context, () => _service.delete(l.id));
        showSnack('Listing deleted.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('My listings')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newListing,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New listing'),
      ),
      body: StreamBuilder<List<Listing>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return const ErrorState();
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!;
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.home_work_outlined,
              title: "You haven't listed anything yet",
              message: 'List land or a house in a few minutes. Our team reviews every listing before it goes live.',
              action: FilledButton(onPressed: _newListing, child: const Text('List your property')),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final l = items[i];
              final sold = l.status == ListingStatus.sold;
              return ListingTile(
                listing: l,
                showFavorite: false,
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        StatusChip(l.status),
                        if (l.verificationStatus == VerificationStatus.pendingReview)
                          const Pill(label: 'Verification in progress', color: Colors.orange),
                      ],
                    ),
                    if (l.status == ListingStatus.rejected && (l.rejectionReason ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          l.rejectionReason!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                        ),
                      ),
                  ],
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (a) => _onAction(a, l),
                  itemBuilder: (_) => [
                    if (!sold) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (!sold && !l.isVerified && l.verificationStatus != VerificationStatus.pendingReview)
                      const PopupMenuItem(value: 'verify', child: Text('Get verified')),
                    if (l.status == ListingStatus.approved)
                      const PopupMenuItem(value: 'sold', child: Text('Mark as sold')),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
