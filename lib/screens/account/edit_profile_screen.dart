import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../core/validators.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final Session _session = context.read<Session>();
  late final _name = TextEditingController(text: _session.profile?.name);
  late final _phone = TextEditingController(text: _session.profile?.phone);
  late final _agency = TextEditingController(text: _session.profile?.agencyName);
  late final _bio = TextEditingController(text: _session.profile?.bio);
  late bool _isAgent = _session.profile?.isAgent ?? false;
  bool _saving = false;
  bool _uploading = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _agency.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _changePhoto() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (file == null) return;
    setState(() => _uploading = true);
    try {
      await _session.users.uploadAvatar(_session.uid!, file);
      showSnack('Profile photo updated.');
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final phone = _phone.text.trim();
      await _session.users.updateProfile(
        _session.uid!,
        name: _name.text,
        phone: phone.isEmpty ? null : Validators.normalizePhone(phone),
        isAgent: _isAgent,
        agencyName: _isAgent ? _agency.text : '',
        bio: _bio.text,
      );
      showSnack('Profile saved.');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final profile = session.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Stack(
                children: [
                  UserAvatar(name: profile?.name ?? '?', photoUrl: profile?.photoUrl, radius: 48),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filled(
                      tooltip: 'Change photo',
                      onPressed: _uploading ? null : _changePhoto,
                      icon: _uploading
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.photo_camera_outlined, size: 20),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline_rounded)),
              validator: Validators.name,
            ),
            const SizedBox(height: 14),
            if ((session.user?.email ?? '').isNotEmpty)
              TextFormField(
                initialValue: session.user?.email,
                enabled: false,
                decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
              ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone (optional)',
                hintText: '07X XXX XXXX',
                helperText: 'Pre-filled on new listings. Never shown unless you add it to a listing.',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: Validators.phone,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _bio,
              maxLines: 3,
              minLines: 2,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'About you (optional)',
                helperText: 'Shown on your public seller profile.',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text("I'm a property agent"),
              subtitle: const Text('Shows an Agent badge on your profile and listings.'),
              value: _isAgent,
              onChanged: (v) => setState(() => _isAgent = v),
            ),
            if (_isAgent)
              TextFormField(
                controller: _agency,
                maxLength: 80,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Agency name (optional)',
                  prefixIcon: Icon(Icons.business_outlined),
                ),
              ),
            const SizedBox(height: 28),
            BusyButton(label: 'Save', onPressed: _saving ? null : _save),
          ],
        ),
      ),
    );
  }
}
