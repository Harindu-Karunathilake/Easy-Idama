import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/ui.dart';
import '../../models/app_user.dart';
import '../../services/admin_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _admin = AdminService();
  late Future<List<AppUser>> _users = _admin.fetchUsers();
  String _query = '';

  void _reload() => setState(() => _users = _admin.fetchUsers());

  Future<void> _act(String action, AppUser u) async {
    final me = context.read<Session>().uid;
    if (u.uid == me && action != 'noop') {
      showSnack("You can't change your own account here.");
      return;
    }
    Future<void> Function()? task;
    switch (action) {
      case 'admin':
        if (!await confirm(context, title: 'Make ${u.name} an admin?',
            message: 'Admins can approve listings, see private documents and manage users.',
            confirmLabel: 'Make admin')) {
          return;
        }
        task = () => _admin.setRole(u.uid, 'admin');
      case 'user':
        task = () => _admin.setRole(u.uid, 'user');
      case 'suspend':
        if (!await confirm(context, title: 'Suspend ${u.name}?',
            message: 'They will be signed out and unable to sign in until reactivated.',
            confirmLabel: 'Suspend', destructive: true)) {
          return;
        }
        task = () => _admin.setStatus(u.uid, 'suspended');
      case 'activate':
        task = () => _admin.setStatus(u.uid, 'active');
      case 'delete':
        if (!await confirm(context, title: 'Delete ${u.name}?',
            message: 'This permanently deletes the account and all of their listings. It cannot be undone.',
            confirmLabel: 'Delete', destructive: true)) {
          return;
        }
        task = () => _admin.deleteUser(u.uid);
    }
    if (task == null || !mounted) return;
    final done = await runWithProgress(context, () async {
      await task!();
      return true;
    });
    if (done == true) {
      showSnack('Done.');
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Users')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              decoration: const InputDecoration(hintText: 'Search by name or email', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<AppUser>>(
              future: _users,
              builder: (context, snap) {
                if (snap.hasError) return ErrorState(onRetry: _reload);
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final users = snap.data!
                    .where((u) => _query.isEmpty ||
                        u.name.toLowerCase().contains(_query) ||
                        u.email.toLowerCase().contains(_query))
                    .toList();
                if (users.isEmpty) return const EmptyState(icon: Icons.person_search_outlined, title: 'No users found');
                return RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: ListView.separated(
                    itemCount: users.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                    itemBuilder: (context, i) {
                      final u = users[i];
                      return ListTile(
                        leading: UserAvatar(name: u.name.isEmpty ? u.email : u.name, photoUrl: u.photoUrl),
                        title: Text(u.name.isEmpty ? '(no name)' : u.name),
                        subtitle: Text(
                          [u.email, if (u.createdAt != null) 'Joined ${Fmt.date(u.createdAt)}'].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (u.role == 'admin')
                              Icon(Icons.admin_panel_settings, color: theme.colorScheme.primary, size: 20),
                            if (u.isSuspended) Icon(Icons.block, color: theme.colorScheme.error, size: 20),
                            PopupMenuButton<String>(
                              onSelected: (a) => _act(a, u),
                              itemBuilder: (_) => [
                                if (u.role != 'admin')
                                  const PopupMenuItem(value: 'admin', child: Text('Make admin'))
                                else
                                  const PopupMenuItem(value: 'user', child: Text('Remove admin')),
                                if (u.isSuspended)
                                  const PopupMenuItem(value: 'activate', child: Text('Reactivate'))
                                else
                                  const PopupMenuItem(value: 'suspend', child: Text('Suspend')),
                                const PopupMenuItem(value: 'delete', child: Text('Delete account')),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
