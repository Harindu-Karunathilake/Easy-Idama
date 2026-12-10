import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../core/ui.dart';
import '../../models/chat.dart';
import '../../models/listing.dart';
import '../../services/chat_service.dart';
import '../../services/report_service.dart';
import '../../state/session.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import '../../core/theme.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chatId, this.other, this.listing});

  /// The conversation currently on screen, so its push notifications are
  /// not shown on top of it.
  static String? openChatId;

  final String chatId;

  /// The other person, when known up front (otherwise read from the thread).
  final ChatParticipant? other;

  /// The listing this chat was opened from (shown as context, sent with the
  /// first message).
  final Listing? listing;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _chat = ChatService();
  final _reports = ReportService();
  final _text = TextEditingController();
  late final Stream<ChatThread?> _thread = _chat.watchThread(widget.chatId);
  late final Stream<List<ChatMessage>> _messages = _chat.watchMessages(widget.chatId);
  bool _sending = false;
  bool _marking = false;

  String get _me => context.read<Session>().uid!;

  @override
  void initState() {
    super.initState();
    ChatScreen.openChatId = widget.chatId;
  }

  @override
  void dispose() {
    if (ChatScreen.openChatId == widget.chatId) ChatScreen.openChatId = null;
    _text.dispose();
    super.dispose();
  }

  ChatParticipant _otherFrom(ChatThread? thread) {
    if (thread != null && thread.participants.isNotEmpty) {
      final fromThread = thread.other(_me);
      if (fromThread.name != 'EasyIdama user' || widget.other == null) return fromThread;
    }
    if (widget.other != null) return widget.other!;
    final ids = widget.chatId.split('_');
    return ChatParticipant(
      uid: ids.firstWhere((id) => id != _me, orElse: () => ''),
      name: 'EasyIdama user',
    );
  }

  Future<void> _send(ChatParticipant other, {required bool firstMessage}) async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    final me = context.read<Session>().asParticipant;
    if (me == null) return;
    setState(() => _sending = true);
    try {
      await _chat.send(
        me: me,
        other: other,
        text: text,
        listingId: firstMessage ? widget.listing?.id : null,
        listingTitle: widget.listing?.title,
      );
      _text.clear();
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _report(ChatParticipant other) async {
    final reason = await promptText(
      context,
      title: 'Report ${other.name}',
      hint: 'What happened?',
      suggestions: ReportReasons.user,
      confirmLabel: 'Send report',
    );
    if (reason == null) return;
    try {
      await _reports.reportUser(reporterId: _me, userId: other.uid, reason: reason, chatId: widget.chatId);
      showSnack('Thanks. Our team will look into it.');
    } catch (e) {
      showError(e);
    }
  }

  Future<void> _toggleBlock(ChatParticipant other, bool blocked) async {
    if (!blocked) {
      final ok = await confirm(
        context,
        title: 'Block ${other.name}?',
        message: "They won't be able to send you messages. You can unblock them later.",
        confirmLabel: 'Block',
        destructive: true,
      );
      if (!ok) return;
    }
    try {
      if (blocked) {
        await _reports.unblock(_me, other.uid);
        showSnack('${other.name} is unblocked.');
      } else {
        await _reports.block(_me, other.uid);
        showSnack('${other.name} is blocked.');
      }
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final me = context.select<Session, String?>((s) => s.uid);
    if (me == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(icon: Icons.lock_outline, title: 'Sign in to chat'),
      );
    }
    return StreamBuilder<ChatThread?>(
      stream: _thread,
      builder: (context, threadSnap) {
        final thread = threadSnap.data;
        final other = _otherFrom(thread);
        if ((thread?.unreadFor(me) ?? 0) > 0 && !_marking) {
          _marking = true;
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            await _chat.markRead(widget.chatId, me);
            _marking = false;
          });
        }
        final otherDeleted = thread?.deletedUsers.contains(other.uid) ?? false;
        return StreamBuilder<bool>(
          stream: _reports.watchBlocked(me, other.uid),
          builder: (context, blockSnap) {
            final blocked = blockSnap.data ?? false;
            return Scaffold(
              appBar: AppBar(
                titleSpacing: 0,
                title: Row(
                  children: [
                    UserAvatar(name: other.name, photoUrl: other.photoUrl, radius: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        otherDeleted ? 'Deleted user' : other.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                actions: [
                  if (other.uid.isNotEmpty)
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'report') _report(other);
                        if (v == 'block') _toggleBlock(other, blocked);
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'report', child: Text('Report user')),
                        PopupMenuItem(value: 'block', child: Text(blocked ? 'Unblock user' : 'Block user')),
                      ],
                    ),
                ],
              ),
              body: Column(
                children: [
                  if (widget.listing != null) _ListingContext(listing: widget.listing!),
                  Expanded(
                    child: StreamBuilder<List<ChatMessage>>(
                      stream: _messages,
                      builder: (context, snap) {
                        if (snap.hasError) return const ErrorState();
                        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                        final messages = snap.data!;
                        if (messages.isEmpty) {
                          return EmptyState(
                            icon: Icons.waving_hand_outlined,
                            title: 'Say hello to ${other.name}',
                            message: widget.listing == null
                                ? 'Messages are private between you two.'
                                : 'Ask about price, documents or a good time to visit.',
                          );
                        }
                        return ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                          itemCount: messages.length,
                          itemBuilder: (context, i) {
                            final m = messages[i];
                            final older = i + 1 < messages.length ? messages[i + 1] : null;
                            final showDay =
                                older == null ||
                                (m.sentAt != null &&
                                    older.sentAt != null &&
                                    !DateUtils.isSameDay(m.sentAt, older.sentAt));
                            return Column(
                              children: [
                                if (showDay && m.sentAt != null) _DayDivider(m.sentAt!),
                                _Bubble(message: m, mine: m.senderId == me),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                  if (otherDeleted)
                    _Notice('This account has been deleted.', theme)
                  else if (blocked)
                    _Notice('You blocked ${other.name}. Unblock them to send messages.', theme)
                  else
                    _Composer(
                      controller: _text,
                      sending: _sending,
                      onSend: () => _send(other, firstMessage: thread == null),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, this.theme);
  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        color: theme.colorScheme.surfaceContainerHighest,
        child: Text(text, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
      ),
    );
  }
}

class _ListingContext extends StatelessWidget {
  const _ListingContext({required this.listing});
  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      child: InkWell(
        onTap: () => openListing(context, listing),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              AppImage(listing.coverImage, width: 44, height: 44, borderRadius: BorderRadius.circular(AppRadius.sm)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      Fmt.price(listing.price, currency: listing.currency),
                      style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayDivider extends StatelessWidget {
  const _DayDivider(this.day);
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final label = DateUtils.isSameDay(day, now)
        ? 'Today'
        : DateUtils.isSameDay(day, now.subtract(const Duration(days: 1)))
        ? 'Yesterday'
        : Fmt.date(day);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(label, style: Theme.of(context).textTheme.labelSmall),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bg = mine ? scheme.primary : scheme.surfaceContainerHighest;
    final fg = mine ? scheme.onPrimary : scheme.onSurface;
    final viewing = message.type == MessageType.viewingRequest;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(AppRadius.lg),
              topRight: const Radius.circular(AppRadius.lg),
              bottomLeft: Radius.circular(mine ? AppRadius.lg : 4),
              bottomRight: Radius.circular(mine ? 4 : AppRadius.lg),
            ),
          ),
          // Text reads from the left; the timestamp sits bottom-right.
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (viewing)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.event_available_rounded, size: 16, color: fg),
                        const SizedBox(width: 6),
                        Text(
                          'Viewing request · ${Fmt.dateTime(message.viewingAt)}',
                          style: theme.textTheme.labelMedium?.copyWith(color: fg, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                SelectableText(message.text, style: theme.textTheme.bodyMedium?.copyWith(color: fg)),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      message.isPending ? 'Sending…' : Fmt.time(message.sentAt),
                      style: theme.textTheme.labelSmall?.copyWith(color: fg.withValues(alpha: 0.7), fontSize: 10.5),
                    ),
                    if (mine && message.isPending) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.schedule_rounded, size: 11, color: fg.withValues(alpha: 0.7)),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.sending, required this.onSend});

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Write a message',
                  counterText: '',
                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 6),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => IconButton.filled(
                tooltip: 'Send',
                style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: sending || value.text.trim().isEmpty ? null : onSend,
                icon: sending
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
