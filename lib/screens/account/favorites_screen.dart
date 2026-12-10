import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../state/favorites_store.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final _service = ListingService();
  final Map<String, Listing?> _cache = {};
  bool _loading = false;

  Future<void> _load(List<String> ids) async {
    final missing = ids.where((id) => !_cache.containsKey(id)).toList();
    if (missing.isEmpty || _loading) return;
    _loading = true;
    final loaded = await _service.getMany(missing);
    if (!mounted) return;
    setState(() {
      for (final id in missing) {
        _cache[id] = loaded.where((l) => l.id == id).firstOrNull;
      }
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ids = context.watch<FavoritesStore>().ids;
    if (ids.any((id) => !_cache.containsKey(id))) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load(ids));
    }
    final items = ids.map((id) => _cache[id]).whereType<Listing>().toList();
    final pending = ids.any((id) => !_cache.containsKey(id));
    return Scaffold(
      appBar: AppBar(title: const Text('Saved listings')),
      body: ids.isEmpty
          ? const EmptyState(
              icon: Icons.favorite_border_rounded,
              title: 'Nothing saved yet',
              message: 'Tap the heart on any listing to keep it here.',
            )
          : items.isEmpty && pending
              ? const Center(child: CircularProgressIndicator())
              : items.isEmpty
                  ? const EmptyState(
                      icon: Icons.heart_broken_outlined,
                      title: 'Your saved listings are no longer available',
                      message: 'They may have been sold or removed.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => ListingTile(listing: items[i]),
                    ),
    );
  }
}
