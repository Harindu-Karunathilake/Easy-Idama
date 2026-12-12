import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../models/listing_filter.dart';
import '../../models/saved_search.dart';
import '../../services/growth_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../auth/auth_guard.dart';
import '../search/search_screen.dart';

/// Saved searches. With alerts on, the user gets a notification as soon as a
/// matching listing goes live.
class SavedSearchesScreen extends StatelessWidget {
  const SavedSearchesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<Session>().uid;
    final service = GrowthService();
    return Scaffold(
      appBar: AppBar(title: const Text('Saved searches')),
      body: uid == null
          ? const EmptyState(icon: Icons.bookmark_border_rounded, title: 'Sign in to save searches')
          : StreamBuilder<List<SavedSearch>>(
              stream: service.watchSavedSearches(uid),
              builder: (context, snap) {
                if (snap.hasError) return const ErrorState();
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final items = snap.data!;
                if (items.isEmpty) {
                  return const EmptyState(
                    icon: Icons.notifications_active_outlined,
                    title: 'No saved searches yet',
                    message: 'Search for what you want, then tap the bell to get an alert when a new match is listed.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.page, 8, AppSpacing.page, AppSpacing.xl),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final s = items[i];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
                        title: Text(s.name),
                        subtitle: Text(s.filter.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => SearchScreen(initialFilter: s.filter, standalone: true)),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: s.alerts ? 'Turn off alerts' : 'Turn on alerts',
                              onPressed: () => service.setSearchAlerts(uid, s, !s.alerts).catchError(showError),
                              icon: Icon(
                                s.alerts ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
                                color: s.alerts ? Theme.of(context).colorScheme.primary : null,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              onPressed: () => service.deleteSearch(uid, s.id).catchError(showError),
                              icon: const Icon(Icons.delete_outline_rounded),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

/// Asks for a name and saves [filter] with alerts on. Used by Search.
Future<void> saveSearchFlow(BuildContext context, ListingFilter filter) async {
  if (!await requireAccount(context, reason: 'Sign in to get alerts for new listings.')) return;
  if (!context.mounted) return;
  final name = await promptText(
    context,
    title: 'Get alerts for this search',
    hint: filter.summary,
    confirmLabel: 'Save',
    required: false,
  );
  if (name == null || !context.mounted) return;
  try {
    await GrowthService().saveSearch(context.read<Session>().uid!, name: name, filter: filter);
    showSnack("Saved. We'll notify you when a new match is listed.");
  } catch (e) {
    showError(e);
  }
}
