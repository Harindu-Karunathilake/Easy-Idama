import 'package:material_ui/material_ui.dart';

import '../../services/admin_service.dart';
import '../../widgets/common.dart';
import 'admin_listings_screen.dart';
import 'admin_professionals_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_settings_screen.dart';
import 'admin_users_screen.dart';
import 'listing_review_screen.dart';
import 'verification_queue_screen.dart';
import '../../core/ui.dart';
import '../../services/market_service.dart';
import '../deed_check/deed_checks_screen.dart';
import 'admin_landmarks_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _admin = AdminService();
  late Future<AdminStats> _stats = _admin.stats();

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() => _stats = _admin.stats());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Admin')),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _stats = _admin.stats());
          await _stats;
        },
        child: FutureBuilder<AdminStats>(
          future: _stats,
          builder: (context, snap) {
            final s = snap.data;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (snap.hasError)
                  ErrorState(
                    message: 'Could not load the numbers. Check the Firestore indexes are deployed.',
                    onRetry: () => setState(() => _stats = _admin.stats()),
                  ),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.6,
                  children: [
                    _Stat(
                      'Waiting for review',
                      s?.pendingListings,
                      Icons.pending_actions_outlined,
                      highlight: (s?.pendingListings ?? 0) > 0,
                      onTap: () => _open(const ListingReviewScreen()),
                    ),
                    _Stat(
                      'Verification requests',
                      s?.pendingVerifications,
                      Icons.verified_outlined,
                      highlight: (s?.pendingVerifications ?? 0) > 0,
                      onTap: () => _open(const VerificationQueueScreen()),
                    ),
                    _Stat(
                      'Open reports',
                      s?.openReports,
                      Icons.flag_outlined,
                      highlight: (s?.openReports ?? 0) > 0,
                      onTap: () => _open(const AdminReportsScreen()),
                    ),
                    _Stat(
                      'Live listings',
                      s?.liveListings,
                      Icons.public_rounded,
                      onTap: () => _open(const AdminListingsScreen()),
                    ),
                    _Stat(
                      'Sold',
                      s?.soldListings,
                      Icons.sell_outlined,
                      onTap: () => _open(const AdminListingsScreen()),
                    ),
                    _Stat(
                      'Users',
                      s?.users,
                      Icons.people_outline_rounded,
                      onTap: () => _open(const AdminUsersScreen()),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.pending_actions_outlined),
                        title: const Text('Review new listings'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(const ListingReviewScreen()),
                      ),
                      ListTile(
                        leading: const Icon(Icons.verified_outlined),
                        title: const Text('Verification requests'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(const VerificationQueueScreen()),
                      ),
                      ListTile(
                        leading: const Icon(Icons.flag_outlined),
                        title: const Text('Reports'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(const AdminReportsScreen()),
                      ),
                      ListTile(
                        leading: const Icon(Icons.list_alt_rounded),
                        title: const Text('All listings'),
                        subtitle: const Text('Feature, remove, or upgrade listings from the old app'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(const AdminListingsScreen()),
                      ),
                      ListTile(
                        leading: const Icon(Icons.people_outline_rounded),
                        title: const Text('Users'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(const AdminUsersScreen()),
                      ),
                      ListTile(
                        leading: const Icon(Icons.gavel_outlined),
                        title: const Text('Lawyers and surveyors'),
                        subtitle: const Text('Directory shown to buyers'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(const AdminProfessionalsScreen()),
                      ),
                      ListTile(
                        leading: const Icon(Icons.fact_check_outlined),
                        title: const Text('Document checks'),
                        subtitle: const Text('Paid deed checks to assign to lawyers'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(const DeedChecksScreen(admin: true)),
                      ),
                      ListTile(
                        leading: const Icon(Icons.place_outlined),
                        title: const Text('Map landmarks'),
                        subtitle: const Text('Expressway exits, stations and hospitals on the map'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(const AdminLandmarksScreen()),
                      ),
                      ListTile(
                        leading: const Icon(Icons.insights_outlined),
                        title: const Text('Refresh market trends'),
                        subtitle: const Text('Runs every night; refresh now after a big import'),
                        trailing: const Icon(Icons.refresh_rounded),
                        onTap: () async {
                          try {
                            await MarketService().refreshTrends();
                            showSnack('Market trends updated.');
                          } catch (e) {
                            showError(e);
                          }
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.tune_rounded),
                        title: const Text('App settings'),
                        subtitle: const Text('Verification fee, boost prices, minimum app version'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(const AdminSettingsScreen()),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon, {this.highlight = false, this.onTap});

  final String label;
  final int? value;
  final IconData icon;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = highlight ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant;
    return Card(
      margin: EdgeInsets.zero,
      color: highlight ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5) : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color),
              Text(
                value?.toString() ?? '–',
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(label, style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}
