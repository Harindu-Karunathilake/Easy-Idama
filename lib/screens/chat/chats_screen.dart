import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../models/chat.dart';
import '../../services/chat_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../auth/auth_guard.dart';
import 'chat_screen.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid);
    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: uid == null
          ? EmptyState(
              icon: Icons.forum_outlined,
              title: 'Talk to buyers and sellers',
              message: 'Sign in to see your conversations.',
              action: FilledButton(
                onPressed: () => requireAccount(context),
                child: const Text('Sign in'),
              ),
            )
          : _ThreadList(uid: uid),
    );
  }
}

class _ThreadList extends StatefulWidget {
  const _ThreadList({required this.uid});

  final String uid;

  @override
  State<_ThreadList> createState() => _ThreadListState();
}

class _ThreadListState extends State<_ThreadList> {
  late Stream<List<ChatThread>> _stream = ChatService().watchThreads(widget.uid);

  @override
  void didUpdateWidget(covariant _ThreadList old) {
    super.didUpdateWidget(old);
    if (old.uid != widget.uid) _stream = ChatService().watchThreads(widget.uid);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<List<ChatThread>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorState(
            onRetry: () => setState(() => _stream = ChatService().watchThreads(widget.uid)),
          );
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final threads = snap.data!;
        if (threads.isEmpty) {
          return const EmptyState(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'No conversations yet',
            message: 'Open a listing and tap "Chat with seller" to start one.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: threads.length,
          separatorBuilder: (_, _) => const Divider(indent: 80, height: 1),
          itemBuilder: (context, i) {
            final t = threads[i];
            final other = t.other(widget.uid);
            final unread = t.unreadFor(widget.uid);
            final mine = t.lastSenderId == widget.uid;
            final deleted = t.deletedUsers.contains(other.uid);
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: UserAvatar(name: other.name, photoUrl: other.photoUrl, radius: 26),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      deleted ? 'Deleted user' : other.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w500),
                    ),
                  ),
                  Text(
                    Fmt.relative(t.lastMessageAt),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: unread > 0 ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (t.listingTitle != null && t.listingTitle!.isNotEmpty)
                    Text(
                      t.listingTitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${mine ? 'You: ' : ''}${t.lastMessage}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: unread > 0 ? theme.colorScheme.onSurface : null,
                            fontWeight: unread > 0 ? FontWeight.w600 : null,
                          ),
                        ),
                      ),
                      if (unread > 0)
                        Badge(label: Text(unread > 99 ? '99+' : '$unread')),
                    ],
                  ),
                ],
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ChatScreen(chatId: t.id, other: other)),
              ),
            );
          },
        );
      },
    );
  }
}
