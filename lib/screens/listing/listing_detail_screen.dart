import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../config/app_config.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../models/chat.dart';
import '../../models/listing.dart';
import '../../services/chat_service.dart';
import '../../services/listing_service.dart';
import '../../services/report_service.dart';
import '../../state/session.dart';
import '../../widgets/app_image.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import '../auth/auth_guard.dart';
import '../chat/chat_screen.dart';
import '../map/map_widgets.dart';
import '../sell/listing_form_screen.dart';
import '../verification/verification_screen.dart';
import 'photo_viewer_screen.dart';

class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({super.key, required this.listingId, this.initial});

  final String listingId;

  /// Shown immediately while the live copy loads.
  final Listing? initial;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  final _service = ListingService();
  late final Stream<Listing?> _stream = _service.watch(widget.listingId);
  Future<List<Listing>>? _similar;
  int _photo = 0;
  bool _collapsed = false;
  static const _expandedHeight = 320.0;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Listing?>(
      stream: _stream,
      initialData: widget.initial,
      builder: (context, snap) {
        final listing = snap.data;
        if (listing == null) {
          return Scaffold(
            appBar: AppBar(),
            body: snap.connectionState == ConnectionState.waiting
                ? const Center(child: CircularProgressIndicator())
                : const EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Listing not available',
                    message: 'It may have been sold, removed, or is waiting for review.',
                  ),
          );
        }
        _similar ??= listing.district.isEmpty ? null : _service.similarTo(listing).catchError((_) => <Listing>[]);
        return _buildPage(context, listing);
      },
    );
  }

  Widget _buildPage(BuildContext context, Listing listing) {
    final theme = Theme.of(context);
    final session = context.watch<Session>();
    final isOwner = session.uid == listing.ownerId;
    final size = Fmt.size(listing.size, listing.sizeUnit);
    final perPerch = Fmt.pricePerPerch(listing.price, listing.size, listing.sizeUnit);

    final onPhoto = !_collapsed;
    return Scaffold(
      body: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) {
          if (n.depth == 0) {
            final collapseAt = _expandedHeight - kToolbarHeight - MediaQuery.paddingOf(context).top - 8;
            final collapsed = n.metrics.pixels > collapseAt;
            if (collapsed != _collapsed) setState(() => _collapsed = collapsed);
          }
          return false;
        },
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: _expandedHeight,
              pinned: true,
              stretch: true,
              backgroundColor: theme.colorScheme.surface,
              // Light status bar icons over the photo; the theme's once collapsed.
              systemOverlayStyle: _collapsed
                  ? null
                  : SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
              leading: Center(
                child: _CircleAction(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onPhoto: onPhoto,
                  onTap: () => Navigator.maybePop(context),
                ),
              ),
              actions: [
                _CircleAction(
                  icon: Icons.share_outlined,
                  tooltip: 'Share',
                  onPhoto: onPhoto,
                  onTap: () => _share(listing),
                ),
                if (!isOwner) ...[
                  const SizedBox(width: 6),
                  FavoriteButton(listingId: listing.id, onImage: onPhoto),
                  PopupMenuButton<String>(
                    icon: _CircleIcon(Icons.more_vert_rounded, onPhoto: onPhoto),
                    onSelected: (_) => _report(listing),
                    itemBuilder: (_) => const [PopupMenuItem(value: 'report', child: Text('Report listing'))],
                  ),
                ] else
                  const SizedBox(width: 8),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    _Gallery(listing: listing, onChanged: (i) => setState(() => _photo = i), index: _photo),
                    // Keeps the status bar and top buttons readable on bright photos.
                    IgnorePointer(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Container(
                          height: 120,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [AppColors.scrim(0.45), Colors.transparent],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isOwner || session.isAdmin) ...[
                      _OwnerPanel(listing: listing, isOwner: isOwner),
                      const SizedBox(height: 16),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Pill(label: listing.category, color: theme.colorScheme.primary),
                        if (listing.isVerified) const VerifiedBadge(),
                        if (listing.status == ListingStatus.sold)
                          const Pill(label: 'Sold', color: AppColors.sold, icon: Icons.sell_rounded),
                        if (listing.negotiable) const Pill(label: 'Negotiable', color: AppColors.warning),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      Fmt.price(listing.price, currency: listing.currency),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: AppColors.priceOf(context),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (perPerch != null)
                      Text(
                        perPerch,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    const SizedBox(height: 8),
                    Text(listing.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.place_outlined, size: 18, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            listing.place.isEmpty ? 'Sri Lanka' : listing.place,
                            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _FactsRow(
                      facts: [
                        if (size.isNotEmpty) (Icons.straighten_rounded, 'Size', size),
                        (Icons.category_outlined, 'Type', listing.category),
                        if (listing.createdAt != null) (Icons.event_outlined, 'Listed', Fmt.date(listing.createdAt)),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'About this property',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      listing.description.isEmpty ? 'No description provided.' : listing.description,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
                    ),
                    if (listing.features.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text('Features', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final f in listing.features)
                            Chip(
                              avatar: const Icon(Icons.check_rounded, size: 16, color: AppColors.verified),
                              label: Text(f),
                            ),
                        ],
                      ),
                    ],
                    if (listing.hasLocation) ...[
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Location',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _directions(listing),
                            icon: const Icon(Icons.directions_outlined, size: 18),
                            label: const Text('Directions'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        child: SizedBox(
                          height: 200,
                          child: FlutterMap(
                            options: MapOptions(
                              initialCenter: LatLng(listing.lat!, listing.lng!),
                              initialZoom: 14,
                              interactionOptions: const InteractionOptions(
                                flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                              ),
                            ),
                            children: [
                              ...baseMapLayers(),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: LatLng(listing.lat!, listing.lng!),
                                    width: 44,
                                    height: 44,
                                    alignment: Alignment.topCenter,
                                    child: Icon(Icons.location_on_rounded, size: 44, color: theme.colorScheme.error),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    _SellerCard(listing: listing),
                    const SizedBox(height: 16),
                    const _SafetyTips(),
                  ],
                ),
              ),
            ),
            if (_similar != null)
              SliverToBoxAdapter(
                child: FutureBuilder<List<Listing>>(
                  future: _similar,
                  builder: (context, snap) {
                    final items = snap.data ?? const [];
                    if (items.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader('More in ${listing.district}'),
                        ListingCarousel(listings: items),
                      ],
                    );
                  },
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 110)),
          ],
        ),
      ),
      bottomNavigationBar: isOwner || listing.status == ListingStatus.sold ? null : _ContactBar(listing: listing),
    );
  }

  Future<void> _share(Listing l) async {
    // The link goes last on its own line: WhatsApp, Facebook, X and others
    // turn it into a card with the photo, price, size, place and features.
    final text = [
      '${Fmt.price(l.price, currency: l.currency)} · ${l.title}',
      [l.category, Fmt.size(l.size, l.sizeUnit), l.place].where((s) => s.isNotEmpty).join(' · '),
      AppConfig.listingShareUrl(l.id),
    ].join('\n');
    await SharePlus.instance.share(ShareParams(text: text, subject: l.title));
  }

  Future<void> _directions(Listing l) async {
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${l.lat},${l.lng}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _report(Listing l) async {
    if (!await requireAccount(context, reason: 'Sign in to report a listing.')) return;
    if (!mounted) return;
    final reason = await promptText(
      context,
      title: 'Report this listing',
      hint: 'Tell us what is wrong (optional details)',
      suggestions: ReportReasons.listing,
      confirmLabel: 'Send report',
    );
    if (reason == null || !mounted) return;
    try {
      await ReportService().reportListing(
        reporterId: context.read<Session>().uid!,
        listingId: l.id,
        ownerId: l.ownerId,
        reason: reason,
      );
      showSnack('Thanks. Our team will review this listing.');
    } catch (e) {
      showError(e);
    }
  }
}

/// White icon on a dark circle while over the photo; a plain icon once the
/// app bar has collapsed onto the page background.
class _CircleIcon extends StatelessWidget {
  const _CircleIcon(this.icon, {required this.onPhoto});
  final IconData icon;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(color: onPhoto ? AppColors.scrim(0.35) : Colors.transparent, shape: BoxShape.circle),
      child: Icon(icon, color: onPhoto ? Colors.white : Theme.of(context).colorScheme.onSurface, size: 22),
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({required this.icon, required this.tooltip, required this.onTap, required this.onPhoto});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: _CircleIcon(icon, onPhoto: onPhoto),
      ),
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery({required this.listing, required this.onChanged, required this.index});

  final Listing listing;
  final ValueChanged<int> onChanged;
  final int index;

  @override
  Widget build(BuildContext context) {
    final urls = listing.imageUrls;
    if (urls.isEmpty) return const AppImage(null);
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: urls.length,
          onPageChanged: onChanged,
          itemBuilder: (context, i) => GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PhotoViewerScreen(urls: urls, initialIndex: i),
              ),
            ),
            child: i == 0 ? Hero(tag: 'listing-${listing.id}', child: AppImage(urls[i])) : AppImage(urls[i]),
          ),
        ),
        if (urls.length > 1)
          Positioned(
            right: 14,
            bottom: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                '${index + 1} / ${urls.length}',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
      ],
    );
  }
}

class _FactsRow extends StatelessWidget {
  const _FactsRow({required this.facts});

  final List<(IconData, String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          for (final (icon, label, value) in facts)
            Expanded(
              child: Column(
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(height: 6),
                  Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  Text(
                    value,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OwnerPanel extends StatelessWidget {
  const _OwnerPanel({required this.listing, required this.isOwner});

  final Listing listing;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = switch (listing.status) {
      ListingStatus.pending =>
        'Our team is reviewing this listing. It will go live once approved, usually within a day.',
      ListingStatus.approved => 'This listing is live and visible to buyers.',
      ListingStatus.rejected =>
        listing.rejectionReason == null || listing.rejectionReason!.isEmpty
            ? 'This listing needs changes before it can go live.'
            : 'Needs changes: ${listing.rejectionReason}',
      ListingStatus.sold => 'Marked as sold. Buyers can still see it, but they can\'t contact you about it.',
    };
    return Card(
      color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(isOwner ? 'Your listing' : 'Admin view', style: theme.textTheme.titleSmall),
                const SizedBox(width: 8),
                StatusChip(listing.status),
              ],
            ),
            const SizedBox(height: 8),
            Text(message, style: theme.textTheme.bodySmall),
            if (isOwner) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (listing.status != ListingStatus.sold)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ListingFormScreen(existing: listing)),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                    ),
                  if (!listing.isVerified && listing.status != ListingStatus.sold)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => VerificationScreen(listingId: listing.id)),
                      ),
                      icon: const Icon(Icons.verified_outlined, size: 18),
                      label: const Text('Get verified'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = listing.ownerName.isEmpty ? 'Easy Idama seller' : listing.ownerName;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            UserAvatar(name: name, photoUrl: listing.ownerPhotoUrl, radius: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: theme.textTheme.titleSmall),
                  Text(
                    listing.isVerified ? 'Ownership documents verified' : 'Seller',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (listing.isVerified) const VerifiedBadge(compact: true),
          ],
        ),
      ),
    );
  }
}

class _SafetyTips extends StatelessWidget {
  const _SafetyTips();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: AppColors.warning.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.shield_outlined, color: AppColors.warning),
                const SizedBox(width: 8),
                Text('Buy safely', style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '• Visit the land and meet the seller in person before paying anything.\n'
              '• Check the deed and survey plan at the Land Registry with a notary or lawyer.\n'
              '• Never send an advance payment to "hold" a property.',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactBar extends StatelessWidget {
  const _ContactBar({required this.listing});

  final Listing listing;

  ChatParticipant get _seller => ChatParticipant(
    uid: listing.ownerId,
    name: listing.ownerName.isEmpty ? 'Seller' : listing.ownerName,
    photoUrl: listing.ownerPhotoUrl,
  );

  Future<void> _chat(BuildContext context) async {
    if (!await requireAccount(context, reason: 'Sign in to message the seller.', verified: true)) return;
    if (!context.mounted) return;
    final me = context.read<Session>().uid!;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(chatId: ChatThread.idFor(me, listing.ownerId), other: _seller, listing: listing),
      ),
    );
  }

  Future<void> _requestViewing(BuildContext context) async {
    if (!await requireAccount(context, reason: 'Sign in to request a viewing.', verified: true)) return;
    if (!context.mounted) return;
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
      initialDate: now.add(const Duration(days: 1)),
      helpText: 'Choose a viewing date',
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
      helpText: 'Choose a time',
    );
    if (time == null || !context.mounted) return;
    final when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    final session = context.read<Session>();
    try {
      await ChatService().send(
        me: session.asParticipant!,
        other: _seller,
        text: 'Hi, I would like to view "${listing.title}" on ${Fmt.dateTime(when)}. Does that work for you?',
        listingId: listing.id,
        listingTitle: listing.title,
        viewingAt: when,
      );
      if (!context.mounted) return;
      showSnack('Viewing request sent to the seller.');
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ChatScreen(chatId: ChatThread.idFor(session.uid!, listing.ownerId), other: _seller, listing: listing),
        ),
      );
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = listing.contactPhone;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpacing.page, 10, AppSpacing.page, 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -2))],
        ),
        child: Row(
          children: [
            if (phone != null) ...[
              IconButton.outlined(
                tooltip: 'Call seller',
                style: AppTheme.squareIconButton(context, outlined: true),
                onPressed: () => launchUrl(Uri.parse('tel:$phone')),
                icon: const Icon(Icons.call_outlined),
              ),
              const SizedBox(width: 8),
            ],
            IconButton.outlined(
              tooltip: 'Request a viewing',
              style: AppTheme.squareIconButton(context, outlined: true),
              onPressed: () => _requestViewing(context),
              icon: const Icon(Icons.event_available_outlined),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _chat(context),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Chat with seller'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
