import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../models/listing.dart';
import '../../models/listing_filter.dart';
import '../../services/listing_service.dart';
import '../../services/notification_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import '../account/notifications_screen.dart';
import '../auth/auth_guard.dart';
import '../map/map_browse_screen.dart';
import '../search/search_screen.dart';
import '../sell/listing_form_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _service = ListingService();
  final _scroll = ScrollController();

  final List<Listing> _latest = [];
  List<Listing> _featured = const [];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = _latest.isEmpty;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _service.fetchLatest(),
        _service.fetchFeatured().catchError((_) => <Listing>[]),
      ]);
      final page = results[0] as ListingPage;
      setState(() {
        _latest
          ..clear()
          ..addAll(page.items);
        _cursor = page.cursor;
        _hasMore = page.hasMore;
        _featured = results[1] as List<Listing>;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _loading || _cursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _service.fetchLatest(after: _cursor);
      setState(() {
        _latest.addAll(page.items);
        _cursor = page.cursor;
        _hasMore = page.hasMore;
      });
    } catch (_) {
      // Keep what we have; the user can pull to refresh.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _openSearch([ListingFilter filter = const ListingFilter()]) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SearchScreen(initialFilter: filter, standalone: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(child: _Header(onSearch: _openSearch)),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      _CategoryChip(
                        icon: Icons.map_outlined,
                        label: 'Map',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const MapBrowseScreen()),
                        ),
                      ),
                      for (final c in ListingCategories.all)
                        _CategoryChip(
                          icon: _categoryIcon(c),
                          label: c,
                          onTap: () => _openSearch(ListingFilter(category: c)),
                        ),
                      _CategoryChip(
                        icon: Icons.verified_outlined,
                        label: 'Verified',
                        onTap: () => _openSearch(const ListingFilter(verifiedOnly: true)),
                      ),
                    ],
                  ),
                ),
              ),
              if (_loading)
                const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
              else if (_error != null && _latest.isEmpty)
                SliverFillRemaining(child: ErrorState(onRetry: _refresh))
              else ...[
                if (_featured.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SectionHeader('Featured')),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 282,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _featured.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (_, i) => ListingCard(listing: _featured[i], width: 280),
                      ),
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: SectionHeader(
                    'Latest listings',
                    actionLabel: 'See all',
                    onAction: _openSearch,
                  ),
                ),
                if (_latest.isEmpty)
                  SliverToBoxAdapter(
                    child: EmptyState(
                      icon: Icons.landscape_outlined,
                      title: 'No listings yet',
                      message: 'Be the first to list land on EasyIdama.',
                      action: FilledButton.icon(
                        onPressed: () async {
                          final ok = await requireAccount(
                            context,
                            reason: 'Sign in to list your property.',
                            verified: true,
                          );
                          if (!ok || !context.mounted) return;
                          await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const ListingFormScreen()),
                          );
                        },
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('List your property'),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList.separated(
                      itemCount: _latest.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (_, i) => ListingCard(listing: _latest[i]),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: _loadingMore
                          ? const CircularProgressIndicator()
                          : (!_hasMore && _latest.isNotEmpty)
                              ? Text(
                                  "You've seen all the latest listings",
                                  style: theme.textTheme.bodySmall,
                                )
                              : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static IconData _categoryIcon(String c) => switch (c) {
        ListingCategories.land => Icons.landscape_outlined,
        ListingCategories.house => Icons.house_outlined,
        ListingCategories.apartment => Icons.apartment_rounded,
        _ => Icons.storefront_outlined,
      };
}

class _Header extends StatelessWidget {
  const _Header({required this.onSearch});

  final void Function([ListingFilter filter]) onSearch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.watch<Session>();
    final name = session.profile?.firstName;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name == null ? 'Welcome to EasyIdama' : 'Hi, $name 👋',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Find your perfect land',
                      style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              if (session.uid != null)
                StreamBuilder<int>(
                  stream: NotificationService.instance.watchUnreadCount(session.uid!),
                  builder: (context, snap) => IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                    ),
                    icon: Badge(
                      isLabelVisible: (snap.data ?? 0) > 0,
                      label: Text('${snap.data ?? 0}'),
                      child: const Icon(Icons.notifications_none_rounded),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Material(
            color: theme.inputDecorationTheme.fillColor,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onSearch,
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Search by town, district or keyword',
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                    Icon(Icons.tune_rounded, color: theme.colorScheme.primary),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 18),
        label: Text(label),
        onPressed: onTap,
      ),
    );
  }
}
