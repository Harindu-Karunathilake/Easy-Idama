import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../core/ui.dart';
import '../../l10n/l10n.dart';
import '../../models/chat.dart';
import '../../models/market.dart';
import '../../services/analytics.dart';
import '../../services/market_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../auth/auth_guard.dart';
import '../chat/chat_screen.dart';

/// Buyers post what they want; sellers and agents with a match reply in chat.
class WantedScreen extends StatefulWidget {
  const WantedScreen({super.key});

  @override
  State<WantedScreen> createState() => _WantedScreenState();
}

class _WantedScreenState extends State<WantedScreen> {
  final _service = MarketService();
  String? _district;
  late Stream<List<WantedRequest>> _open = _service.watchOpenWanted();

  Future<void> _post() async {
    if (!await requireAccount(context, reason: 'Sign in to post what you are looking for.', verified: true)) return;
    if (!mounted) return;
    final session = context.read<Session>();
    final draft = await showModalBottomSheet<WantedRequest>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _WantedForm(uid: session.uid!, name: session.profile?.name ?? 'Buyer'),
    );
    if (draft == null) return;
    try {
      await _service.postWanted(draft);
      Analytics.log('post_wanted', {'category': draft.category, 'district': draft.district});
      showSnack('Posted. Sellers with a matching property will be told.');
    } catch (e) {
      showError(e);
    }
  }

  void _reply(WantedRequest w) async {
    if (!await requireAccount(context, reason: 'Sign in to reply to buyers.', verified: true)) return;
    if (!mounted) return;
    final me = context.read<Session>().uid!;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: ChatThread.idFor(me, w.userId),
          other: ChatParticipant(uid: w.userId, name: w.userName),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid);
    return DefaultTabController(
      length: uid == null ? 1 : 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.wantedTitle),
          bottom: uid == null
              ? null
              : TabBar(
                  tabs: [
                    Tab(text: context.l10n.wantedTitle),
                    Tab(text: context.l10n.wantedMine),
                  ],
                ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _post,
          icon: const Icon(Icons.add_rounded),
          label: Text(context.l10n.wantedPost),
        ),
        body: TabBarView(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: DropdownButtonFormField<String?>(
                    initialValue: _district,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'District', isDense: true),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All districts')),
                      for (final d in SriLanka.districts) DropdownMenuItem(value: d, child: Text(d)),
                    ],
                    onChanged: (v) => setState(() {
                      _district = v;
                      _open = _service.watchOpenWanted(district: v);
                    }),
                  ),
                ),
                Expanded(
                  child: _WantedList(
                    stream: _open,
                    empty: const EmptyState(
                      icon: Icons.person_search_outlined,
                      title: 'No requests yet',
                      message: 'Buyers who post what they want show up here.',
                    ),
                    itemBuilder: (w) => _WantedTile(
                      wanted: w,
                      action: w.userId == uid
                          ? null
                          : TextButton(onPressed: () => _reply(w), child: Text(context.l10n.wantedRespond)),
                    ),
                  ),
                ),
              ],
            ),
            if (uid != null)
              _WantedList(
                stream: _service.watchMyWanted(uid),
                empty: const EmptyState(
                  icon: Icons.campaign_outlined,
                  title: 'Tell sellers what you want',
                  message: 'Post the type, area and budget. Sellers with a match will message you.',
                ),
                itemBuilder: (w) => _WantedTile(
                  wanted: w,
                  mine: true,
                  action: PopupMenuButton<String>(
                    onSelected: (v) async {
                      try {
                        if (v == 'toggle') await _service.setWantedOpen(w.id, !w.open);
                        if (v == 'delete') await _service.deleteWanted(w.id);
                      } catch (e) {
                        showError(e);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'toggle', child: Text(w.open ? 'Mark as found' : 'Reopen')),
                      const PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WantedList extends StatelessWidget {
  const _WantedList({required this.stream, required this.empty, required this.itemBuilder});

  final Stream<List<WantedRequest>> stream;
  final Widget empty;
  final Widget Function(WantedRequest) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<WantedRequest>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) return const ErrorState();
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final items = snap.data!;
        if (items.isEmpty) return empty;
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, i) => itemBuilder(items[i]),
        );
      },
    );
  }
}

class _WantedTile extends StatelessWidget {
  const _WantedTile({required this.wanted, this.action, this.mine = false});

  final WantedRequest wanted;
  final Widget? action;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final w = wanted;
    final facts = [
      if (w.minPerches != null) 'At least ${w.minPerches!.round()} perches',
      if (w.maxPrice != null) 'Up to ${Fmt.price(w.maxPrice)}',
    ].join(' · ');
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(w.headline, style: theme.textTheme.titleSmall),
                  if (facts.isNotEmpty) Text(facts, style: theme.textTheme.bodyMedium),
                  if (w.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(w.note, style: theme.textTheme.bodySmall),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    mine
                        ? '${w.open ? 'Open' : 'Found'} · ${w.notifiedSellers} sellers told · ${Fmt.date(w.createdAt)}'
                        : '${w.userName} · ${Fmt.date(w.createdAt)}',
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

class _WantedForm extends StatefulWidget {
  const _WantedForm({required this.uid, required this.name});

  final String uid;
  final String name;

  @override
  State<_WantedForm> createState() => _WantedFormState();
}

class _WantedFormState extends State<_WantedForm> {
  String _category = ListingCategories.land;
  String _purpose = 'sale';
  String? _district;
  final _budget = TextEditingController();
  final _perches = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _budget.dispose();
    _perches.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    if (_district == null) {
      showSnack('Choose a district.', error: true);
      return;
    }
    Navigator.pop(
      context,
      WantedRequest(
        id: '',
        userId: widget.uid,
        userName: widget.name,
        category: _category,
        district: _district!,
        purpose: _purpose,
        maxPrice: Fmt.parsePrice(_budget.text),
        minPerches: double.tryParse(_perches.text.trim()),
        note: _note.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.l10n.wantedPost, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'sale', label: Text(context.l10n.purposeSale)),
                ButtonSegment(value: 'rent', label: Text(context.l10n.purposeRent)),
                ButtonSegment(value: 'lease', label: Text(context.l10n.purposeLease)),
              ],
              selected: {_purpose},
              onSelectionChanged: (v) => setState(() => _purpose = v.first),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final c in ListingCategories.all)
                  ChoiceChip(
                    label: Text(c),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = c),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _district,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'District'),
              items: [for (final d in SriLanka.districts) DropdownMenuItem(value: d, child: Text(d))],
              onChanged: (v) => setState(() => _district = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _budget,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _purpose == 'sale' ? 'Budget (optional)' : 'Monthly budget (optional)',
                prefixText: 'Rs ',
              ),
            ),
            if (_category == ListingCategories.land) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _perches,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'At least (perches, optional)'),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 500,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(labelText: 'Anything else? (optional)'),
            ),
            FilledButton(onPressed: _submit, child: Text(context.l10n.wantedPost)),
          ],
        ),
      ),
    );
  }
}
