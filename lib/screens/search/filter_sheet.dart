import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../models/listing_filter.dart';

/// Bottom sheet for editing a [ListingFilter]. Returns the new filter.
Future<ListingFilter?> showFilterSheet(BuildContext context, ListingFilter current) {
  return showModalBottomSheet<ListingFilter>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _FilterSheet(initial: current),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});

  final ListingFilter initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ListingFilter _f = widget.initial;
  late final _minPrice = TextEditingController(text: _num(widget.initial.minPrice));
  late final _maxPrice = TextEditingController(text: _num(widget.initial.maxPrice));
  late final _minSize = TextEditingController(text: _num(widget.initial.minPerches));
  late final _maxSize = TextEditingController(text: _num(widget.initial.maxPerches));

  static String _num(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toInt().toString() : '$v');

  @override
  void dispose() {
    _minPrice.dispose();
    _maxPrice.dispose();
    _minSize.dispose();
    _maxSize.dispose();
    super.dispose();
  }

  void _apply() {
    final result = _f.copyWith(
      minPrice: () => Fmt.parsePrice(_minPrice.text),
      maxPrice: () => Fmt.parsePrice(_maxPrice.text),
      minPerches: () => double.tryParse(_minSize.text.replaceAll(',', '')),
      maxPerches: () => double.tryParse(_maxSize.text.replaceAll(',', '')),
    );
    Navigator.pop(context, result);
  }

  void _clear() {
    setState(() {
      _f = _f.cleared();
      _minPrice.clear();
      _maxPrice.clear();
      _minSize.clear();
      _maxSize.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (context, scroll) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(child: Text('Filters', style: theme.textTheme.titleLarge)),
                  TextButton(onPressed: _clear, child: const Text('Clear all')),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _label('Buy or rent'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (key, label) in [
                        (null, 'Any'),
                        ('sale', 'For sale'),
                        ('rent', 'For rent'),
                        ('lease', 'For lease'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _f.purpose == key,
                          onSelected: (_) => setState(() => _f = _f.copyWith(purpose: () => key)),
                        ),
                    ],
                  ),
                  _label('Property type'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Any'),
                        selected: _f.category == null,
                        onSelected: (_) => setState(() => _f = _f.copyWith(category: () => null)),
                      ),
                      for (final c in ListingCategories.all)
                        ChoiceChip(
                          label: Text(c),
                          selected: _f.category == c,
                          onSelected: (_) => setState(() => _f = _f.copyWith(category: () => c)),
                        ),
                    ],
                  ),
                  _label('District'),
                  DropdownButtonFormField<String?>(
                    initialValue: _f.district,
                    isExpanded: true,
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.place_outlined)),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('All of Sri Lanka')),
                      for (final d in SriLanka.districts) DropdownMenuItem(value: d, child: Text(d)),
                    ],
                    onChanged: (v) => setState(() => _f = _f.copyWith(district: () => v)),
                  ),
                  _label('Price (Rs)'),
                  Row(
                    children: [
                      Expanded(child: _numberField(_minPrice, 'Min', 'e.g. 2M')),
                      const SizedBox(width: 12),
                      Expanded(child: _numberField(_maxPrice, 'Max', 'e.g. 15M')),
                    ],
                  ),
                  _label('Land size (perches)'),
                  Row(
                    children: [
                      Expanded(child: _numberField(_minSize, 'Min', 'e.g. 10')),
                      const SizedBox(width: 12),
                      Expanded(child: _numberField(_maxSize, 'Max', 'e.g. 40')),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '1 acre = 160 perches. Listings in acres are converted automatically.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Verified listings only'),
                    subtitle: const Text('Deeds checked by the Easy Idama team'),
                    value: _f.verifiedOnly,
                    onChanged: (v) => setState(() => _f = _f.copyWith(verifiedOnly: v)),
                  ),
                  _label('Sort by'),
                  RadioGroup<ListingSort>(
                    groupValue: _f.sort,
                    onChanged: (v) => setState(() => _f = _f.copyWith(sort: v)),
                    child: Column(
                      children: [
                        for (final s in ListingSort.values)
                          RadioListTile<ListingSort>(
                            contentPadding: EdgeInsets.zero,
                            value: s,
                            title: Text(s.label),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: _apply, child: const Text('Show results')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );

  Widget _numberField(TextEditingController c, String label, String hint) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, hintText: hint),
      );
}
