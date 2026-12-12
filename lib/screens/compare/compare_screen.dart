import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../state/compare_store.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';

/// Two or three listings side by side: price, size, price per perch, place
/// and features. Listings are added from a listing page's menu.
class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  final _service = ListingService();
  Future<List<Listing>>? _future;
  String _key = '';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CompareStore>();
    final ids = store.ids;
    if (ids.join(',') != _key) {
      _key = ids.join(',');
      _future = _service.getMany(ids);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compare'),
        actions: [if (ids.isNotEmpty) TextButton(onPressed: store.clear, child: const Text('Clear'))],
      ),
      body: ids.isEmpty
          ? const EmptyState(
              icon: Icons.compare_arrows_rounded,
              title: 'Nothing to compare yet',
              message: 'Open a listing, tap ⋮ and choose "Add to compare". You can compare up to 3.',
            )
          : FutureBuilder<List<Listing>>(
              future: _future,
              builder: (context, snap) {
                if (snap.hasError) return const ErrorState();
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final items = snap.data!;
                if (items.isEmpty) {
                  return const EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'These listings are no longer available',
                  );
                }
                return _Table(listings: items, onRemove: store.remove);
              },
            ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.listings, required this.onRemove});

  final List<Listing> listings;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cheapestPerPerch = listings
        .map((l) => l.perches == null || l.price <= 0 ? null : l.price / l.perches!)
        .whereType<double>()
        .fold<double?>(null, (min, v) => min == null || v < min ? v : min);

    final rows = <(String, String Function(Listing))>[
      ('Price', (l) => Fmt.price(l.price, currency: l.currency)),
      ('Size', (l) => Fmt.size(l.size, l.sizeUnit).isEmpty ? '–' : Fmt.size(l.size, l.sizeUnit)),
      ('Per perch', (l) => Fmt.pricePerPerch(l.price, l.size, l.sizeUnit) ?? '–'),
      ('Type', (l) => l.category),
      ('Place', (l) => l.place.isEmpty ? '–' : l.place),
      ('Verified', (l) => l.isVerified ? 'Yes' : 'No'),
      ('Negotiable', (l) => l.negotiable ? 'Yes' : 'No'),
      ('Listed', (l) => l.createdAt == null ? '–' : Fmt.date(l.createdAt)),
      ('Features', (l) => l.features.isEmpty ? '–' : l.features.join(', ')),
    ];

    const columnWidth = 150.0;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.page, 4, AppSpacing.page, AppSpacing.xl),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const FixedColumnWidth(columnWidth),
          columnWidths: const {0: FixedColumnWidth(84)},
          defaultVerticalAlignment: TableCellVerticalAlignment.top,
          border: TableBorder(horizontalInside: BorderSide(color: theme.colorScheme.outlineVariant)),
          children: [
            TableRow(
              children: [
                const SizedBox.shrink(),
                for (final l in listings)
                  Padding(
                    padding: const EdgeInsets.only(right: 10, bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => openListing(context, l),
                          child: AppImage(
                            l.coverImage,
                            width: columnWidth - 10,
                            height: 96,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                        TextButton.icon(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
                          onPressed: () => onRemove(l.id),
                          icon: const Icon(Icons.close_rounded, size: 16),
                          label: const Text('Remove'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            for (final (label, value) in rows)
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                  for (final l in listings)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 10, 10, 10),
                      child: Text(
                        value(l),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: label == 'Price' ? FontWeight.w700 : null,
                          color:
                              label == 'Per perch' &&
                                  cheapestPerPerch != null &&
                                  listings.length > 1 &&
                                  l.perches != null &&
                                  l.price > 0 &&
                                  (l.price / l.perches!) == cheapestPerPerch
                              ? AppColors.verified
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
