import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/ui.dart';
import '../../services/admin_service.dart';
import '../../widgets/common.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final _admin = AdminService();
  final _form = GlobalKey<FormState>();
  final _fee = TextEditingController();
  final _minBuild = TextEditingController();
  bool _loading = true;
  String _currentBuild = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _admin.verificationFee(),
        _admin.minSupportedBuild(),
        PackageInfo.fromPlatform().then((i) => int.tryParse(i.buildNumber) ?? 0),
      ]);
      _fee.text = '${results[0]}';
      _minBuild.text = '${results[1]}';
      _currentBuild = '${results[2]}';
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _fee.dispose();
    _minBuild.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final fee = int.parse(_fee.text.trim());
    final minBuild = int.parse(_minBuild.text.trim());
    try {
      await _admin.setVerificationFee(fee);
      await _admin.setMinSupportedBuild(minBuild);
      showSnack('Settings saved.');
    } catch (e) {
      showError(e);
    }
  }

  String? _int(String? v, {int min = 0}) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null || n < min) return 'Enter a whole number${min > 0 ? ' of at least $min' : ''}';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('App settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text('Verification fee', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _fee,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(prefixText: 'Rs ', helperText: 'Charged once per listing through PayHere'),
                    validator: (v) => _int(v, min: 100),
                  ),
                  const SizedBox(height: 28),
                  Text('Minimum supported app build', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _minBuild,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      helperText: 'Phones with an older build must update before using the app. '
                          '0 turns this off. This phone runs build $_currentBuild.',
                      helperMaxLines: 3,
                    ),
                    validator: (v) => _int(v),
                  ),
                  const SizedBox(height: 32),
                  BusyButton(label: 'Save', onPressed: _save),
                ],
              ),
            ),
    );
  }
}
