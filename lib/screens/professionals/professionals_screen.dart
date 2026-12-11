import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/professional.dart';
import '../../services/growth_service.dart';
import '../../widgets/common.dart';

/// Directory of lawyers, notaries, surveyors and valuers buyers can contact
/// before buying. Entries are added by admins.
class ProfessionalsScreen extends StatefulWidget {
  const ProfessionalsScreen({super.key, this.district});

  final String? district;

  @override
  State<ProfessionalsScreen> createState() => _ProfessionalsScreenState();
}

class _ProfessionalsScreenState extends State<ProfessionalsScreen> {
  final _service = GrowthService();
  late Future<List<Professional>> _all = _service.professionals();
  ProfessionalType? _type;
  late String? _district = widget.district;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Lawyers and surveyors')),
      body: FutureBuilder<List<Professional>>(
        future: _all,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState(onRetry: () => setState(() => _all = _service.professionals()));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!
              .where((p) => _type == null || p.type == _type)
              .where((p) => _district == null || p.district == _district)
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.page, 4, AppSpacing.page, AppSpacing.xl),
            children: [
              Text(
                'Check the deed, survey plan and approvals with a professional before you pay. '
                'Easy Idama lists these contacts for convenience and is not responsible for their services.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: _type == null,
                        onSelected: (_) => setState(() => _type = null),
                      ),
                    ),
                    for (final t in ProfessionalType.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(t.label),
                          selected: _type == t,
                          onSelected: (_) => setState(() => _type = t),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: _district,
                decoration: const InputDecoration(labelText: 'District', prefixIcon: Icon(Icons.place_outlined)),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All districts')),
                  for (final d in SriLanka.districts) DropdownMenuItem(value: d, child: Text(d)),
                ],
                onChanged: (v) => setState(() => _district = v),
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                const EmptyState(
                  icon: Icons.person_search_outlined,
                  title: 'No one listed here yet',
                  message: 'Try another district or type. We add new professionals regularly.',
                )
              else
                for (final p in items) _ProfessionalCard(p),
            ],
          );
        },
      ),
    );
  }
}

class _ProfessionalCard extends StatelessWidget {
  const _ProfessionalCard(this.p);
  final Professional p;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.name, style: theme.textTheme.titleSmall),
            Text(
              [p.type.label, if (p.district.isNotEmpty) p.district].join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary),
            ),
            if (p.about.isNotEmpty) ...[const SizedBox(height: 6), Text(p.about, style: theme.textTheme.bodySmall)],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (p.phone.isNotEmpty)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                    onPressed: () => launchUrl(Uri.parse('tel:${p.phone}')),
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: const Text('Call'),
                  ),
                if (p.email.isNotEmpty)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                    onPressed: () => launchUrl(Uri.parse('mailto:${p.email}')),
                    icon: const Icon(Icons.mail_outline_rounded, size: 18),
                    label: const Text('Email'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
