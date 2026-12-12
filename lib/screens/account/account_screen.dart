import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';

import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../state/compare_store.dart';
import '../../state/favorites_store.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../admin/admin_dashboard_screen.dart';
import '../compare/compare_screen.dart';
import '../profile/seller_profile_screen.dart';
import '../professionals/professionals_screen.dart';
import 'saved_searches_screen.dart';
import '../auth/auth_guard.dart';
import '../auth/verify_email_screen.dart';
import 'edit_profile_screen.dart';
import 'favorites_screen.dart';
import 'help_screen.dart';
import 'my_listings_screen.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';
import '../deed_check/deed_checks_screen.dart';
import '../agent/agent_tools_screen.dart';
import '../wanted/wanted_screen.dart';
import '../trends/market_trends_screen.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  void _push(BuildContext context, Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.watch<Session>();
    final profile = session.profile;
    final favourites = context.select<FavoritesStore, int>((f) => f.ids.length);
    final comparing = context.select<CompareStore, int>((c) => c.ids.length);

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.navAccount)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          if (!session.isSignedIn)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.account_circle_outlined, size: 56, color: theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(context.l10n.signInTitle, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(context.l10n.signInPitch, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => requireAccount(context),
                        child: Text(context.l10n.signInOrCreate),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Card(
              child: InkWell(
                onTap: () => _push(context, const EditProfileScreen()),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      UserAvatar(
                        name: profile?.name ?? session.user?.email ?? '?',
                        photoUrl: profile?.photoUrl,
                        radius: 30,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (profile?.name.isNotEmpty ?? false) ? profile!.name : 'Your profile',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              (session.user?.email ?? '').isNotEmpty
                                  ? session.user!.email!
                                  : (session.user?.phoneNumber ?? ''),
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                            if (session.isAdmin)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Administrator',
                                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Icon(Icons.edit_outlined),
                    ],
                  ),
                ),
              ),
            ),
            if (!session.canPost)
              Card(
                color: theme.colorScheme.errorContainer,
                child: ListTile(
                  leading: Icon(Icons.mark_email_unread_outlined, color: theme.colorScheme.onErrorContainer),
                  title: Text('Confirm your email', style: TextStyle(color: theme.colorScheme.onErrorContainer)),
                  subtitle: Text(
                    'Needed to post listings and send messages.',
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onErrorContainer),
                  onTap: () => _push(context, const VerifyEmailScreen()),
                ),
              ),
            const SizedBox(height: 8),
            _Group(
              children: [
                _Item(
                  icon: Icons.home_work_outlined,
                  title: context.l10n.myListings,
                  onTap: () => _push(context, const MyListingsScreen()),
                ),
                _Item(
                  icon: Icons.favorite_border_rounded,
                  title: context.l10n.savedListings,
                  trailing: favourites > 0 ? Text('$favourites') : null,
                  onTap: () => _push(context, const FavoritesScreen()),
                ),
                _Item(
                  icon: Icons.manage_search_rounded,
                  title: context.l10n.savedSearches,
                  onTap: () => _push(context, const SavedSearchesScreen()),
                ),
                _Item(
                  icon: Icons.fact_check_outlined,
                  title: context.l10n.deedChecks,
                  onTap: () => _push(context, const DeedChecksScreen()),
                ),
                _Item(
                  icon: Icons.work_outline_rounded,
                  title: 'Agent tools',
                  trailing: (profile?.boostCredits ?? 0) > 0 ? Text('${profile!.boostCredits} credits') : null,
                  onTap: () => _push(context, const AgentToolsScreen()),
                ),
                _Item(
                  icon: Icons.notifications_none_rounded,
                  title: context.l10n.notifications,
                  onTap: () => _push(context, const NotificationsScreen()),
                ),
                _Item(
                  icon: Icons.storefront_outlined,
                  title: context.l10n.publicProfile,
                  onTap: () => _push(
                    context,
                    SellerProfileScreen(
                      uid: session.uid!,
                      fallbackName: profile?.name ?? '',
                      fallbackPhotoUrl: profile?.photoUrl,
                    ),
                  ),
                ),
              ],
            ),
            if (session.isAdmin)
              _Group(
                children: [
                  _Item(
                    icon: Icons.admin_panel_settings_outlined,
                    title: context.l10n.adminDashboard,
                    onTap: () => _push(context, const AdminDashboardScreen()),
                  ),
                ],
              ),
          ],
          _Group(
            children: [
              _Item(
                icon: Icons.compare_arrows_rounded,
                title: context.l10n.compareListings,
                trailing: comparing > 0 ? Text('$comparing') : null,
                onTap: () => _push(context, const CompareScreen()),
              ),
              _Item(
                icon: Icons.person_search_outlined,
                title: context.l10n.wantedTitle,
                onTap: () => _push(context, const WantedScreen()),
              ),
              _Item(
                icon: Icons.insights_outlined,
                title: context.l10n.marketTrends,
                onTap: () => _push(context, const MarketTrendsScreen()),
              ),
              _Item(
                icon: Icons.gavel_outlined,
                title: context.l10n.lawyersSurveyors,
                onTap: () => _push(context, const ProfessionalsScreen()),
              ),
            ],
          ),
          _Group(
            children: [
              _Item(
                icon: Icons.settings_outlined,
                title: context.l10n.settings,
                onTap: () => _push(context, const SettingsScreen()),
              ),
              _Item(
                icon: Icons.help_outline_rounded,
                title: context.l10n.helpGuide,
                onTap: () => _push(context, const HelpScreen()),
              ),
            ],
          ),
          if (session.isSignedIn)
            _Group(
              children: [
                _Item(
                  icon: Icons.logout_rounded,
                  title: context.l10n.signOut,
                  color: theme.colorScheme.error,
                  onTap: () async {
                    final ok = await confirm(
                      context,
                      title: 'Sign out?',
                      message: "You'll need to sign in again to chat or manage your listings.",
                      confirmLabel: 'Sign out',
                    );
                    if (ok) await session.signOut();
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(height: 1, indent: 56), children[i]],
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.title, required this.onTap, this.trailing, this.color});

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title, style: TextStyle(color: color)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [?trailing, if (color == null) const Icon(Icons.chevron_right_rounded)],
      ),
      onTap: onTap,
    );
  }
}
