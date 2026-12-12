import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/ui.dart';
import '../../models/app_notification.dart';
import '../../services/notification_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _service = NotificationService.instance;
  late final String? _uid = context.read<Session>().uid;
  late final Stream<List<AppNotification>>? _stream = _uid == null ? null : _service.watch(_uid);

  static IconData _icon(String type) => switch (type) {
    'chat' => Icons.chat_bubble_outline_rounded,
    'listing_approved' => Icons.check_circle_outline_rounded,
    'listing_rejected' => Icons.error_outline_rounded,
    'verification_approved' => Icons.verified_outlined,
    'verification_pending' => Icons.hourglass_top_rounded,
    'verification_rejected' => Icons.gpp_maybe_outlined,
    'admin_listing' || 'admin_verification' || 'admin_report' => Icons.admin_panel_settings_outlined,
    'saved_search' => Icons.manage_search_rounded,
    'price_drop' => Icons.trending_down_rounded,
    'listing_boosted' => Icons.rocket_launch_outlined,
    _ => Icons.notifications_none_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_stream == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: const EmptyState(icon: Icons.notifications_none_rounded, title: 'Sign in to see notifications'),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await _service.markAllRead(_uid!);
              } catch (e) {
                showError(e);
              }
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: StreamBuilder<List<AppNotification>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return const ErrorState();
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!;
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.notifications_none_rounded,
              title: "You're all caught up",
              message: 'Updates about your listings and messages will appear here.',
            );
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final n = items[i];
              return Dismissible(
                key: ValueKey(n.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: theme.colorScheme.error,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  child: Icon(Icons.delete_outline_rounded, color: theme.colorScheme.onError),
                ),
                onDismissed: (_) => _service.delete(_uid!, n.id).catchError(showError),
                child: ListTile(
                  tileColor: n.read ? null : theme.colorScheme.primaryContainer.withValues(alpha: 0.25),
                  leading: CircleAvatar(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(_icon(n.type), color: theme.colorScheme.onPrimaryContainer, size: 20),
                  ),
                  title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w700)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (n.body.isNotEmpty) Text(n.body),
                      const SizedBox(height: 2),
                      Text(Fmt.relative(n.createdAt), style: theme.textTheme.labelSmall),
                    ],
                  ),
                  onTap: () {
                    if (!n.read) _service.markRead(_uid!, n.id).ignore();
                    NotificationService.open({'type': n.type, ...n.data});
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
