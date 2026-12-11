import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../models/listing.dart';
import '../../models/saved_search.dart';
import '../../services/growth_service.dart';
import '../../services/listing_service.dart';
import '../../state/session.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import '../boost/boost_screen.dart';
import '../listing/listing_detail_screen.dart' show ListingStatsRow;
import '../sell/listing_form_screen.dart';
import '../verification/verification_screen.dart';
import '../../core/theme.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen> {
  final _service = ListingService();
  late final Stream<List<Listing>> _stream = _service.watchMine(context.read<Session>().uid!);

  final _growth = GrowthService();

  /// Ids picked for a bulk action (long-press a listing to start).
  final _selected = <String>{};
  bool get _selecting => _selected.isNotEmpty;

  Future<void> _newListing() => openSellFlow(context);

  void _toggle(Listing l) => setState(() => _selected.contains(l.id) ? _selected.remove(l.id) : _selected.add(l.id));

  Future<void> _bulkSold(List<Listing> items) async {
    final live = items
        .where((l) => _selected.contains(l.id) && l.status == ListingStatus.approved)
        .map((l) => l.id)
        .toList();
    if (live.isEmpty) {
      showSnack('Only live listings can be marked as sold.');
      return;
    }
    final ok = await confirm(
      context,
      title: 'Mark ${live.length} as sold?',
      message: 'Buyers will see them as sold and can no longer contact you about them. This cannot be undone.',
      confirmLabel: 'Mark as sold',
    );
    if (!ok || !mounted) return;
    await runWithProgress(context, () => _service.markSoldMany(live));
    setState(_selected.clear);
    showSnack('${live.length} marked as sold.');
  }

  Future<void> _bulkDelete() async {
    final ids = _selected.toList();
    final ok = await confirm(
      context,
      title: 'Delete ${ids.length} ${ids.length == 1 ? 'listing' : 'listings'}?',
      message: 'They will be permanently removed with their photos and documents.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await runWithProgress(context, () => _service.deleteMany(ids));
    setState(_selected.clear);
    showSnack('Deleted.');
  }

  Future<void> _onAction(String action, Listing l) async {
    switch (action) {
      case 'edit':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => ListingFormScreen(existing: l)));
      case 'boost':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => BoostScreen(listingId: l.id)));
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
    return StreamBuilder<List<Listing>>(
      stream: _stream,
      builder: (context, snap) {
        final items = snap.data ?? const <Listing>[];
        return PopScope(
          canPop: !_selecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(_selected.clear);
          },
          child: Scaffold(
            appBar: _selecting
                ? AppBar(
                    leading: IconButton(
                      tooltip: 'Cancel',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(_selected.clear),
                    ),
                    title: Text('${_selected.length} selected'),
                    actions: [
                      IconButton(
                        tooltip: 'Select all',
                        icon: const Icon(Icons.select_all_rounded),
                        onPressed: () => setState(() => _selected.addAll(items.map((l) => l.id))),
                      ),
                      IconButton(
                        tooltip: 'Mark as sold',
                        icon: const Icon(Icons.sell_outlined),
                        onPressed: () => _bulkSold(items),
                      ),
                      IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: _bulkDelete,
                      ),
                    ],
                  )
                : AppBar(title: const Text('My listings')),
            floatingActionButton: _selecting
                ? null
                : FloatingActionButton.extended(
                    onPressed: _newListing,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('New listing'),
                  ),
            body: _body(context, theme, snap, items),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, ThemeData theme, AsyncSnapshot<List<Listing>> snap, List<Listing> items) {
    return Builder(
      builder: (context) {
        if (snap.hasError) return const ErrorState();
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        if (items.isEmpty) {
          return EmptyState(
            icon: Icons.home_work_outlined,
            title: "You haven't listed anything yet",
            message: 'List land or a house in a few minutes. Our team reviews every listing before it goes live.',
            action: FilledButton(onPressed: _newListing, child: const Text('List your property')),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final l = items[i];
            final sold = l.status == ListingStatus.sold;
            final selected = _selected.contains(l.id);
            return GestureDetector(
              onLongPress: () => _toggle(l),
              child: Container(
                decoration: selected
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: theme.colorScheme.primary, width: 2),
                      )
                    : null,
                child: ListingTile(
                  listing: l,
                  showFavorite: false,
                  onTap: _selecting ? () => _toggle(l) : null,
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          StatusChip(l.status),
                          if (l.verificationStatus == VerificationStatus.pendingReview)
                            const Pill(label: 'Verification in progress', color: AppColors.warning),
                        ],
                      ),
                      if (l.status == ListingStatus.approved || sold)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: StreamBuilder<ListingStats>(
                            stream: _growth.watchStats(l.id),
                            builder: (context, s) =>
                                ListingStatsRow(stats: s.data ?? const ListingStats(), dense: true),
                          ),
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
                  trailing: _selecting
                      ? Checkbox(value: selected, onChanged: (_) => _toggle(l))
                      : PopupMenuButton<String>(
                          onSelected: (a) => _onAction(a, l),
                          itemBuilder: (_) => [
                            if (!sold) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                            if (!sold && !l.isVerified && l.verificationStatus != VerificationStatus.pendingReview)
                              const PopupMenuItem(value: 'verify', child: Text('Get verified')),
                            if (l.status == ListingStatus.approved)
                              const PopupMenuItem(value: 'boost', child: Text('Boost')),
                            if (l.status == ListingStatus.approved)
                              const PopupMenuItem(value: 'sold', child: Text('Mark as sold')),
                            const PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
