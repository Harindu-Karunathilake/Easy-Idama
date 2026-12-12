import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/listing.dart';
import '../../models/listing_filter.dart';
import '../../services/listing_service.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../services/analytics.dart';
import '../../l10n/l10n.dart';
import '../account/saved_searches_screen.dart';
import '../map/map_browse_screen.dart';
import 'filter_sheet.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialFilter = const ListingFilter(), this.standalone = false});

  final ListingFilter initialFilter;

  /// True when pushed as its own route (shows a back button).
  final bool standalone;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _historyKey = 'searchHistory';

  final _service = ListingService();
  late final _query = TextEditingController(text: widget.initialFilter.query);
  late ListingFilter _filter = widget.initialFilter;

  // Server results for the current category/district; keyword and ranges are
  // re-applied locally as the user types.
  List<Listing> _scanned = const [];
  String? _scannedKey;
  List<Listing> _results = const [];
  List<String> _history = const [];
  bool _loading = true;
  Object? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _run();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _history = prefs.getStringList(_historyKey) ?? const []);
  }

  Future<void> _remember(String q) async {
    final term = q.trim();
    if (term.length < 2) return;
    Analytics.search(term, category: _filter.category, district: _filter.district);
    final next = [term, ..._history.where((h) => h.toLowerCase() != term.toLowerCase())].take(8).toList();
    setState(() => _history = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_historyKey, next);
  }

  Future<void> _clearHistory() async {
    setState(() => _history = const []);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
  }

  Future<void> _run({bool force = false}) async {
    final key = '${_filter.category}|${_filter.district}';
    if (!force && key == _scannedKey) {
      setState(() => _results = _filter.apply(_scanned));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final base = ListingFilter(category: _filter.category, district: _filter.district);
      final scanned = await _service.search(base);
      if (!mounted) return;
      setState(() {
        _scanned = scanned;
        _scannedKey = key;
        _results = _filter.apply(scanned);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onQueryChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      setState(() => _filter = _filter.copyWith(query: q));
      _run();
    });
  }

  Future<void> _openFilters() async {
    final next = await showFilterSheet(context, _filter);
    if (next == null) return;
    setState(() => _filter = next.copyWith(query: _query.text));
    _run();
  }

  void _useHistory(String term) {
    _query.text = term;
    setState(() => _filter = _filter.copyWith(query: term));
    _run();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showHistory = _query.text.isEmpty && _history.isNotEmpty && _filter.activeCount == 0;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.standalone,
        title: const Text('Search'),
        actions: [
          IconButton(
            tooltip: context.l10n.getSearchAlerts,
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: _filter.activeCount == 0 && _query.text.trim().isEmpty
                ? () => showSnack('Pick a district, type or keyword first, then save the search.')
                : () => saveSearchFlow(context, _filter.copyWith(query: _query.text)),
          ),
          IconButton(
            tooltip: 'Map view',
            icon: const Icon(Icons.map_outlined),
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => MapBrowseScreen(listings: _results))),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.page, 4, AppSpacing.page, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _query,
                    autofocus: widget.standalone && widget.initialFilter.isEmpty,
                    textInputAction: TextInputAction.search,
                    onChanged: _onQueryChanged,
                    onSubmitted: _remember,
                    decoration: InputDecoration(
                      hintText: 'Town, district or keyword',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _query.clear();
                                _onQueryChanged('');
                              },
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Badge(
                  isLabelVisible: _filter.activeCount > 0,
                  label: Text('${_filter.activeCount}'),
                  child: IconButton.filledTonal(
                    tooltip: 'Filters',
                    style: AppTheme.squareIconButton(context),
                    onPressed: _openFilters,
                    icon: const Icon(Icons.tune_rounded),
                  ),
                ),
              ],
            ),
          ),
          if (_filter.activeCount > 0)
            _ActiveFilters(
              filter: _filter,
              onChanged: (f) {
                setState(() => _filter = f);
                _run();
              },
            ),
          if (showHistory)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.page, 4, 8, 4),
              child: Row(
                children: [
                  Text('Recent searches', style: theme.textTheme.titleSmall),
                  const Spacer(),
                  TextButton(onPressed: _clearHistory, child: const Text('Clear')),
                ],
              ),
            ),
          if (showHistory)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final h in _history)
                      ActionChip(
                        avatar: const Icon(Icons.history_rounded, size: 16),
                        label: Text(h),
                        onPressed: () => _useHistory(h),
                      ),
                  ],
                ),
              ),
            ),
          Expanded(child: _body(theme)),
        ],
      ),
    );
  }

  Widget _body(ThemeData theme) {
    if (_loading && _scanned.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(onRetry: () => _run(force: true));
    if (_results.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No matching listings',
        message: 'Try a different keyword, or widen the price or size range.',
        action: _filter.activeCount > 0
            ? OutlinedButton(
                onPressed: () {
                  setState(() => _filter = _filter.cleared());
                  _run();
                },
                child: const Text('Clear filters'),
              )
            : null,
      );
    }
    return RefreshIndicator(
      onRefresh: () => _run(force: true),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(AppSpacing.page, 8, AppSpacing.page, 24),
        itemCount: _results.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == 0) {
            return Text(
              '${_results.length} ${_results.length == 1 ? 'property' : 'properties'} · ${_filter.sort.label}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            );
          }
          return ListingTile(listing: _results[i - 1]);
        },
      ),
    );
  }
}

class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters({required this.filter, required this.onChanged});

  final ListingFilter filter;
  final ValueChanged<ListingFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      if (filter.category != null) _chip(filter.category!, () => onChanged(filter.copyWith(category: () => null))),
      if (filter.district != null) _chip(filter.district!, () => onChanged(filter.copyWith(district: () => null))),
      if (filter.minPrice != null || filter.maxPrice != null)
        _chip(
          'Rs ${_short(filter.minPrice) ?? '0'} – ${_short(filter.maxPrice) ?? 'any'}',
          () => onChanged(filter.copyWith(minPrice: () => null, maxPrice: () => null)),
        ),
      if (filter.minPerches != null || filter.maxPerches != null)
        _chip(
          '${filter.minPerches?.round() ?? 0} – ${filter.maxPerches?.round() ?? 'any'} perches',
          () => onChanged(filter.copyWith(minPerches: () => null, maxPerches: () => null)),
        ),
      if (filter.verifiedOnly) _chip('Verified', () => onChanged(filter.copyWith(verifiedOnly: false))),
      if (filter.purpose != null)
        _chip(
          ListingPurpose.parse(filter.purpose).label,
          () => onChanged(filter.copyWith(purpose: () => null)),
        ),
    ];
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
        children: chips,
      ),
    );
  }

  static String? _short(double? v) {
    if (v == null) return null;
    if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(v % 1e6 == 0 ? 0 : 1)}M';
    if (v >= 1e3) return '${(v / 1e3).round()}K';
    return v.round().toString();
  }

  Widget _chip(String label, VoidCallback onRemove) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: InputChip(label: Text(label), onDeleted: onRemove),
  );
}
