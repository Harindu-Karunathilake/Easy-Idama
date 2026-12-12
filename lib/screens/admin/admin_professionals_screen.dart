import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/ui.dart';
import '../../core/validators.dart';
import '../../models/professional.dart';
import '../../services/growth_service.dart';
import '../../widgets/common.dart';

/// Admins add and edit the lawyers, notaries, surveyors and valuers shown to
/// buyers. Inactive entries are hidden from buyers but kept here.
class AdminProfessionalsScreen extends StatelessWidget {
  const AdminProfessionalsScreen({super.key});

  Future<void> _edit(BuildContext context, [Professional? p]) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => _ProfessionalForm(existing: p)));

  @override
  Widget build(BuildContext context) {
    final service = GrowthService();
    return Scaffold(
      appBar: AppBar(title: const Text('Professionals directory')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add'),
      ),
      body: StreamBuilder<List<Professional>>(
        stream: service.watchAllProfessionals(),
        builder: (context, snap) {
          if (snap.hasError) return const ErrorState();
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!;
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.gavel_outlined,
              title: 'No professionals yet',
              message: 'Add lawyers, notaries and surveyors that buyers can contact.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final p = items[i];
              return Card(
                child: ListTile(
                  title: Text(p.name),
                  subtitle: Text([p.type.label, if (p.district.isNotEmpty) p.district].join(' · ')),
                  trailing: p.active ? null : const Text('Hidden'),
                  onTap: () => _edit(context, p),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ProfessionalForm extends StatefulWidget {
  const _ProfessionalForm({this.existing});
  final Professional? existing;

  @override
  State<_ProfessionalForm> createState() => _ProfessionalFormState();
}

class _ProfessionalFormState extends State<_ProfessionalForm> {
  final _form = GlobalKey<FormState>();
  final _service = GrowthService();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _email = TextEditingController(text: widget.existing?.email);
  late final _about = TextEditingController(text: widget.existing?.about);
  late ProfessionalType _type = widget.existing?.type ?? ProfessionalType.lawyer;
  late String? _district = (widget.existing?.district ?? '').isEmpty ? null : widget.existing!.district;
  late bool _active = widget.existing?.active ?? true;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _about]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final p = Professional(
      id: widget.existing?.id ?? '',
      name: _name.text,
      type: _type,
      district: _district ?? '',
      phone: _phone.text.trim().isEmpty ? '' : Validators.normalizePhone(_phone.text),
      email: _email.text,
      about: _about.text,
      active: _active,
    );
    final ok = await runWithProgress(context, () async {
      await _service.saveProfessional(p);
      return true;
    });
    if (ok == true && mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: 'Delete this entry?',
      message: 'It is removed from the directory for everyone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await runWithProgress(context, () => _service.deleteProfessional(widget.existing!.id));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Add professional' : 'Edit professional'),
        actions: [
          if (widget.existing != null)
            IconButton(tooltip: 'Delete', onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded)),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name or firm'),
              validator: (v) => (v ?? '').trim().length < 3 ? 'Enter a name' : null,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<ProfessionalType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: [for (final t in ProfessionalType.values) DropdownMenuItem(value: t, child: Text(t.label))],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String?>(
              initialValue: _district,
              decoration: const InputDecoration(labelText: 'District'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Island-wide')),
                for (final d in SriLanka.districts) DropdownMenuItem(value: d, child: Text(d)),
              ],
              onChanged: (v) => setState(() => _district = v),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone'),
              validator: Validators.phone,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email (optional)'),
              validator: (v) => (v ?? '').trim().isEmpty ? null : Validators.email(v),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _about,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(labelText: 'About (optional)'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show to buyers'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ),
    );
  }
}
