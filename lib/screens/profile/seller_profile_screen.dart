import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../models/listing.dart';
import '../../models/public_profile.dart';
import '../../services/growth_service.dart';
import '../../services/report_service.dart';
import '../../state/session.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import '../auth/auth_guard.dart';
import '../../l10n/l10n.dart';

/// Public page for a seller or agent: who they are, how long they've been on
/// Easy Idama, their rating, how quickly they reply, and their live listings.
class SellerProfileScreen extends StatefulWidget {
  const SellerProfileScreen({super.key, required this.uid, this.fallbackName = '', this.fallbackPhotoUrl});

  final String uid;

  /// Shown until the public profile loads (from the listing).
  final String fallbackName;
  final String? fallbackPhotoUrl;

  @override
  State<SellerProfileScreen> createState() => _SellerProfileScreenState();
}

class _SellerProfileScreenState extends State<SellerProfileScreen> {
  final _service = GrowthService();
  late final Stream<PublicProfile?> _profile = _service.watchProfile(widget.uid);
  late final Stream<List<Review>> _reviews = _service.watchReviews(widget.uid);
  late final Future<List<Listing>> _listings = _service.sellerListings(widget.uid);

  Future<void> _report() async {
    if (!await requireAccount(context, reason: 'Sign in to report a user.')) return;
    if (!mounted) return;
    final reason = await promptText(
      context,
      title: 'Report this seller',
      hint: 'Tell us what happened',
      suggestions: ReportReasons.user,
      confirmLabel: 'Send report',
    );
    if (reason == null || !mounted) return;
    try {
      await ReportService().reportUser(reporterId: context.read<Session>().uid!, userId: widget.uid, reason: reason);
      showSnack('Thanks. Our team will look into it.');
    } catch (e) {
      showError(e);
    }
  }

  Future<void> _rate(Review? mine) async {
    if (!await requireAccount(context, reason: 'Sign in to rate this seller.', verified: true)) return;
    if (!mounted) return;
    final result = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReviewSheet(initial: mine),
    );
    if (result == null || !mounted) return;
    final session = context.read<Session>();
    final me = session.asParticipant!;
    try {
      await _service.saveReview(
        sellerUid: widget.uid,
        reviewerUid: me.uid,
        reviewerName: me.name,
        reviewerPhotoUrl: me.photoUrl,
        rating: result.$1,
        text: result.$2,
      );
      showSnack('Thanks for your review.');
    } catch (e) {
      // The rules only allow reviews from people who have chatted with the seller.
      showSnack('You can rate sellers after you have chatted with them in Easy Idama.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final me = context.watch<Session>().uid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Seller'),
        actions: [
          if (me != widget.uid)
            PopupMenuButton<String>(
              onSelected: (_) => _report(),
              itemBuilder: (_) => const [PopupMenuItem(value: 'report', child: Text('Report seller'))],
            ),
        ],
      ),
      body: StreamBuilder<PublicProfile?>(
        stream: _profile,
        builder: (context, snap) {
          final p = snap.data;
          final name = (p?.name.isNotEmpty ?? false)
              ? p!.name
              : (widget.fallbackName.isEmpty ? 'Easy Idama seller' : widget.fallbackName);
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.page, 4, AppSpacing.page, AppSpacing.xl),
            children: [
              Row(
                children: [
                  UserAvatar(name: name, photoUrl: p?.photoUrl ?? widget.fallbackPhotoUrl, radius: 36),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                        if (p?.isAgent ?? false) ...[
                          const SizedBox(height: 4),
                          Pill(
                            label: p!.agencyName.isEmpty ? 'Property agent' : 'Agent · ${p.agencyName}',
                            color: theme.colorScheme.primary,
                            icon: Icons.badge_outlined,
                          ),
                        ],
                        if (p?.phoneVerified ?? false) ...[
                          const SizedBox(height: 4),
                          Pill(
                            label: context.l10n.phoneVerified,
                            color: AppColors.verified,
                            icon: Icons.verified_user_outlined,
                          ),
                        ],
                        if (p?.joinedAt != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'On Easy Idama since ${Fmt.date(p!.joinedAt).split(' ').skip(1).join(' ')}',
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FutureBuilder<List<Listing>>(
                future: _listings,
                builder: (context, ls) {
                  final listings = ls.data ?? const <Listing>[];
                  return _StatsRow(
                    profile: p,
                    live: ls.hasData ? listings.length : null,
                    verified: ls.hasData ? listings.where((l) => l.isVerified).length : null,
                  );
                },
              ),
              if (p?.replyLabel != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 18, color: AppColors.verified),
                    const SizedBox(width: 6),
                    Text(p!.replyLabel!),
                  ],
                ),
              ],
              if ((p?.bio ?? '').isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(p!.bio, style: theme.textTheme.bodyMedium?.copyWith(height: 1.5)),
              ],
              StreamBuilder<List<Review>>(
                stream: _reviews,
                builder: (context, rs) {
                  final reviews = rs.data ?? const <Review>[];
                  final mine = reviews.where((r) => r.reviewerId == me).firstOrNull;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        'Reviews',
                        padding: const EdgeInsets.only(top: 20, bottom: 4),
                        actionLabel: me == widget.uid ? null : (mine == null ? 'Rate seller' : 'Edit your review'),
                        onAction: () => _rate(mine),
                      ),
                      if (reviews.isEmpty)
                        Text(
                          'No reviews yet. Buyers who have chatted with this seller can leave one.',
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        )
                      else
                        for (final r in reviews) _ReviewTile(r),
                    ],
                  );
                },
              ),
              FutureBuilder<List<Listing>>(
                future: _listings,
                builder: (context, ls) {
                  final listings = ls.data ?? const <Listing>[];
                  if (listings.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader('Live listings', padding: const EdgeInsets.only(top: 20, bottom: 8)),
                      for (final l in listings)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ListingTile(listing: l),
                        ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.profile, required this.live, required this.verified});

  final PublicProfile? profile;
  final int? live;
  final int? verified;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = profile;
    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          stat(
            p?.hasRatings ?? false ? '★ ${p!.ratingAverage.toStringAsFixed(1)}' : '–',
            p?.hasRatings ?? false ? '${p!.ratingCount} ${p.ratingCount == 1 ? 'review' : 'reviews'}' : 'No ratings',
          ),
          stat(live == null ? '…' : '$live', 'Live listings'),
          stat(verified == null ? '…' : '$verified', 'Verified'),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile(this.review);
  final Review review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(name: review.reviewerName, photoUrl: review.reviewerPhotoUrl, radius: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(review.reviewerName, style: theme.textTheme.titleSmall)),
                    Text(Fmt.relative(review.updatedAt), style: theme.textTheme.bodySmall),
                  ],
                ),
                StarRow(rating: review.rating),
                if (review.text.isNotEmpty) Text(review.text, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.rating, this.size = 16, this.onTap});

  final int rating;
  final double size;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            onTap: onTap == null ? null : () => onTap!(i),
            child: Padding(
              padding: EdgeInsets.only(right: onTap == null ? 1 : 6),
              child: Icon(
                i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size,
                color: AppColors.featured,
              ),
            ),
          ),
      ],
    );
  }
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({this.initial});
  final Review? initial;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  late int _rating = widget.initial?.rating ?? 0;
  late final _text = TextEditingController(text: widget.initial?.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.page,
        0,
        AppSpacing.page,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rate this seller', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'How was dealing with them? Be fair and stick to your own experience.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          StarRow(rating: _rating, size: 36, onTap: (r) => setState(() => _rating = r)),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            maxLines: 4,
            minLines: 2,
            maxLength: 1000,
            decoration: const InputDecoration(hintText: 'What went well, or what could be better? (optional)'),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _rating == 0 ? null : () => Navigator.pop(context, (_rating, _text.text)),
              child: const Text('Post review'),
            ),
          ),
        ],
      ),
    );
  }
}
