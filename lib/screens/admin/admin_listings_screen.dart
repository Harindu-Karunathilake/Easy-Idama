import 'package:material_ui/material_ui.dart';

import '../../core/ui.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import '../../core/theme.dart';

/// Every listing, including ones created by the first app version.
class AdminListingsScreen extends StatefulWidget {
  const AdminListingsScreen({super.key});

  @override
  State<AdminListingsScreen> createState() => _AdminListingsScreenState();
}

class _AdminListingsScreenState extends State<AdminListingsScreen> {
  final _service = ListingService();
  late Future<List<Listing>> _all = _service.fetchAllForAdmin();
  ListingStatus? _status;
  String _query = '';

  void _reload() => setState(() => _all = _service.fetchAllForAdmin());

  Future<void> _upgradeLegacy(List<Listing> all) async {
    final legacy = all.where((l) => l.createdAt == null).toList();
    if (legacy.isEmpty) {
      showSnack('Every listing already has the new fields.');
      return;
    }
    final ok = await confirm(
      context,
      title: 'Upgrade ${legacy.length} old listings?',
      message: 'Listings from the first app version get the fields the new app needs and are put in the '
          'review queue, so you can approve the ones that should be live.',
      confirmLabel: 'Upgrade',
    );
    if (!ok || !mounted) return;
    final progress = ValueNotifier('Starting…');
    await runWithProgress(context, () async {
      for (var i = 0; i < legacy.length; i++) {
        progress.value = 'Upgrading ${i + 1} of ${legacy.length}…';
        await _service.backfillLegacy(legacy[i]);
      }
    }, progress: progress);
    progress.dispose();
    _reload();
  }

  Future<void> _act(String action, Listing l) async {
    switch (action) {
      case 'feature':
      case 'unfeature':
        await runWithProgress(context, () => _service.setFeatured(l.id, action == 'feature'));
        _reload();
      case 'delete':
        final ok = await confirm(
          context,
          title: 'Delete "${l.title}"?',
          message: 'The listing and its files are removed permanently.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!ok || !mounted) return;
        await runWithProgress(context, () => _service.delete(l.id));
        _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Listing>>(
      future: _all,
      builder: (context, snap) {
        final all = snap.data ?? const <Listing>[];
        final items = all.where((l) {
          if (_status != null && l.status != _status) return false;
          return _query.isEmpty || l.searchText.contains(_query) || l.ownerName.toLowerCase().contains(_query);
        }).toList();
        return Scaffold(
          appBar: AppBar(
            title: Text(snap.hasData ? 'All listings (${all.length})' : 'All listings'),
            actions: [
              IconButton(
                tooltip: 'Upgrade old listings',
                icon: const Icon(Icons.upgrade_rounded),
                onPressed: snap.hasData ? () => _upgradeLegacy(all) : null,
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: TextField(
                  decoration: const InputDecoration(hintText: 'Search listings or sellers', prefixIcon: Icon(Icons.search)),
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: _status == null,
                        onSelected: (_) => setState(() => _status = null),
                      ),
                    ),
                    for (final s in ListingStatus.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(s.label),
                          selected: _status == s,
                          onSelected: (_) => setState(() => _status = s),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: snap.hasError
                    ? ErrorState(onRetry: _reload)
                    : !snap.hasData
                        ? const Center(child: CircularProgressIndicator())
                        : items.isEmpty
                            ? const EmptyState(icon: Icons.search_off_rounded, title: 'No listings')
                            : RefreshIndicator(
                                onRefresh: () async => _reload(),
                                child: ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                  itemCount: items.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                                  itemBuilder: (context, i) {
                                    final l = items[i];
                                    return ListingTile(
                                      listing: l,
                                      subtitle: Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          StatusChip(l.status),
                                          if (l.featured)
                                            const Pill(label: 'Featured', color: AppColors.featured, icon: Icons.star_rounded),
                                          if (l.createdAt == null)
                                            const Pill(label: 'Old app', color: AppColors.neutral),
                                        ],
                                      ),
                                      trailing: PopupMenuButton<String>(
                                        onSelected: (a) => _act(a, l),
                                        itemBuilder: (_) => [
                                          if (l.isLive)
                                            PopupMenuItem(
                                              value: l.featured ? 'unfeature' : 'feature',
                                              child: Text(l.featured ? 'Remove from featured' : 'Feature on home'),
                                            ),
                                          const PopupMenuItem(value: 'delete', child: Text('Delete')),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
              ),
            ],
          ),
        );
      },
    );
  }
}
