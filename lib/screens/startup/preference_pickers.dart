import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../state/preferences_store.dart';
import '../../core/theme.dart';

IconData categoryIcon(String category) => switch (category) {
  ListingCategories.land => Icons.landscape_outlined,
  ListingCategories.house => Icons.house_outlined,
  ListingCategories.apartment => Icons.apartment_rounded,
  _ => Icons.storefront_outlined,
};

/// "What brings you here?" choice cards.
class IntentPicker extends StatelessWidget {
  const IntentPicker({super.key, required this.value, required this.onChanged});

  final UserIntent? value;
  final ValueChanged<UserIntent> onChanged;

  static const _options = [
    (UserIntent.buy, Icons.search_rounded, 'Buy land or a home', 'Find property and talk to sellers'),
    (UserIntent.sell, Icons.sell_outlined, 'Sell my property', 'List it free and reach serious buyers'),
    (UserIntent.explore, Icons.explore_outlined, 'Just exploring', 'See what is out there and what it costs'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        for (final (intent, icon, title, subtitle) in _options)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: value == intent ? scheme.primaryContainer : scheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                side: BorderSide(
                  color: value == intent ? scheme.primary : scheme.outlineVariant,
                  width: value == intent ? 2 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                onTap: () => onChanged(intent),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(icon, size: 28, color: scheme.primary),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: theme.textTheme.titleSmall),
                            const SizedBox(height: 2),
                            Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      Icon(
                        value == intent ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                        color: value == intent ? scheme.primary : scheme.outline,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Property types and districts, both multi-select.
class InterestsPicker extends StatelessWidget {
  const InterestsPicker({super.key, required this.categories, required this.districts, required this.onChanged});

  final Set<String> categories;
  final Set<String> districts;
  final void Function(Set<String> categories, Set<String> districts) onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Set<String> toggled(Set<String> set, String value, bool on) =>
        on ? ({...set, value}) : (set.where((v) => v != value).toSet());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Property type', style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in ListingCategories.all)
              FilterChip(
                // The icon already marks the chip; a checkmark would cover it.
                showCheckmark: false,
                avatar: Icon(
                  categories.contains(c) ? Icons.check_rounded : categoryIcon(c),
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                label: Text(c),
                selected: categories.contains(c),
                onSelected: (on) => onChanged(toggled(categories, c, on), districts),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: Text('Districts', style: theme.textTheme.titleSmall)),
            if (districts.isNotEmpty)
              TextButton(onPressed: () => onChanged(categories, const {}), child: const Text('Clear')),
          ],
        ),
        Text(
          'Leave empty to see all of Sri Lanka.',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in SriLanka.districts)
              FilterChip(
                label: Text(d),
                selected: districts.contains(d),
                onSelected: (on) => onChanged(categories, toggled(districts, d, on)),
              ),
          ],
        ),
      ],
    );
  }
}
