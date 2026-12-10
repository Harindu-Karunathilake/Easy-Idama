import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../state/preferences_store.dart';
import '../startup/preference_pickers.dart';

/// Edit the answers given during onboarding.
class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({super.key});

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  late final PreferencesStore _store = context.read<PreferencesStore>();
  late UserIntent? _intent = _store.intent;
  late Set<String> _categories = _store.categories;
  late Set<String> _districts = _store.districts;

  Future<void> _save() async {
    await _store.save(intent: _intent, categories: _categories, districts: _districts);
    showSnack('Your interests are saved.');
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Your interests')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            'We use these to pick listings for your home screen. They stay on this phone.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          Text('What brings you here', style: theme.textTheme.titleSmall),
          const SizedBox(height: 10),
          IntentPicker(value: _intent, onChanged: (v) => setState(() => _intent = v)),
          const SizedBox(height: 12),
          InterestsPicker(
            categories: _categories,
            districts: _districts,
            onChanged: (c, d) => setState(() {
              _categories = c;
              _districts = d;
            }),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(onPressed: _save, child: const Text('Save')),
        ),
      ),
    );
  }
}
