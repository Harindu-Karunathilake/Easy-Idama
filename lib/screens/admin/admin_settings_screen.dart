import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/ui.dart';
import '../../services/admin_service.dart';
import '../../services/payment_service.dart';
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
  final _boost7 = TextEditingController();
  final _boost30 = TextEditingController();
  final _deedFee = TextEditingController();
  final _packs = TextEditingController();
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
      final plans = await PaymentService().boostPlans();
      int price(int days) => plans.where((p) => p.days == days).firstOrNull?.priceLkr ?? 0;
      _boost7.text = '${price(7)}';
      _boost30.text = '${price(30)}';
      final payments = PaymentService();
      _deedFee.text = '${await payments.deedCheckFee()}';
      _packs.text = (await payments.creditPacks()).map((p) => '${p.credits}:${p.priceLkr}').join(', ');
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
    _boost7.dispose();
    _boost30.dispose();
    _deedFee.dispose();
    _packs.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final fee = int.parse(_fee.text.trim());
    final minBuild = int.parse(_minBuild.text.trim());
    try {
      await _admin.setVerificationFee(fee);
      await _admin.setMinSupportedBuild(minBuild);
      final b7 = int.parse(_boost7.text.trim());
      final b30 = int.parse(_boost30.text.trim());
      await _admin.setBoostPlans({if (b7 > 0) 7: b7, if (b30 > 0) 30: b30});
      await _admin.setPaidExtras(deedCheckFee: int.parse(_deedFee.text.trim()), creditPacks: _parsePacks(_packs.text)!);
      showSnack('Settings saved.');
    } catch (e) {
      showError(e);
    }
  }

  /// "5:6000, 12:12600" → {credits: price}, or null when it doesn't parse.
  static Map<int, int>? _parsePacks(String text) {
    final out = <int, int>{};
    for (final part in text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty)) {
      final kv = part.split(':');
      final credits = kv.length == 2 ? int.tryParse(kv[0].trim()) : null;
      final price = kv.length == 2 ? int.tryParse(kv[1].trim()) : null;
      if (credits == null || price == null || credits <= 0 || price <= 0) return null;
      out[credits] = price;
    }
    return out.isEmpty ? null : out;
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
                    decoration: const InputDecoration(
                      prefixText: 'Rs ',
                      helperText: 'Charged once per listing through PayHere',
                    ),
                    validator: (v) => _int(v, min: 100),
                  ),
                  const SizedBox(height: 28),
                  Text('Boost prices', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _boost7,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: '7 days', prefixText: 'Rs '),
                          validator: (v) => _int(v),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _boost30,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: '30 days', prefixText: 'Rs '),
                          validator: (v) => _int(v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sellers pay this to feature a live listing on Home. 0 hides that option.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 28),
                  Text('Document check fee', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _deedFee,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      prefixText: 'Rs ',
                      helperText: 'Buyers pay this to have a lawyer check a listing\'s deed',
                    ),
                    validator: (v) => _int(v, min: 100),
                  ),
                  const SizedBox(height: 28),
                  Text('Boost credit packs', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _packs,
                    decoration: const InputDecoration(
                      helperText: 'credits:price pairs, e.g. 5:6000, 12:12600, 30:27000',
                    ),
                    validator: (v) => _parsePacks(v ?? '') == null ? 'Use credits:price pairs separated by commas' : null,
                  ),
                  const SizedBox(height: 28),
                  Text('Minimum supported app build', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _minBuild,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      helperText:
                          'Phones with an older build must update before using the app. '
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
