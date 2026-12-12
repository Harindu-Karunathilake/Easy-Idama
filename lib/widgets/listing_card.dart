import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/listing.dart';
import '../screens/auth/auth_guard.dart';
import '../screens/listing/listing_detail_screen.dart';
import '../state/favorites_store.dart';
import 'app_image.dart';
import 'badges.dart';

void openListing(BuildContext context, Listing listing) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ListingDetailScreen(listingId: listing.id, initial: listing),
    ),
  );
}

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.listingId, this.onImage = true});

  final String listingId;
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    final saved = context.select<FavoritesStore, bool>((f) => f.contains(listingId));
    final icon = Icon(
      saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      color: saved ? AppColors.favorite : (onImage ? Colors.white : null),
      size: 22,
    );
    Future<void> toggle() async {
      if (!await requireAccount(context, reason: 'Sign in to save listings.')) return;
      if (!context.mounted) return;
      await context.read<FavoritesStore>().toggle(listingId);
    }

    if (!onImage) {
      return IconButton(tooltip: saved ? 'Remove from favourites' : 'Save', onPressed: toggle, icon: icon);
    }
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: toggle,
        child: Padding(padding: const EdgeInsets.all(7), child: icon),
      ),
    );
  }
}

/// Large card with a photo on top, for feeds and carousels.
class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.listing, this.width});

  final Listing listing;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = Fmt.size(listing.size, listing.sizeUnit);
    return SizedBox(
      width: width,
      child: Card(
        child: InkWell(
          onTap: () => openListing(context, listing),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 16 / 10,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(tag: 'listing-${listing.id}', child: AppImage(listing.coverImage)),
                    Positioned(left: 10, top: 10, child: CategoryTag(listing.category)),
                    Positioned(right: 8, top: 8, child: FavoriteButton(listingId: listing.id)),
                    if (listing.isVerified) const Positioned(left: 10, bottom: 10, child: VerifiedBadge()),
                    if (listing.isRental)
                      Positioned(
                        left: 10,
                        top: 10,
                        child: Pill(label: listing.purpose.label, color: Colors.white, icon: Icons.key_rounded),
                      ),
                    if (listing.status == ListingStatus.sold)
                      Positioned(
                        right: 10,
                        bottom: 10,
                        child: Pill(label: 'SOLD', color: Colors.white, icon: Icons.sell_rounded),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.priceLabel,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.priceOf(context),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      listing.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.place_outlined, size: 15, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            listing.place.isEmpty ? 'Sri Lanka' : listing.place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ),
                        if (size.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Icon(Icons.straighten_rounded, size: 15, color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 3),
                          Text(
                            size,
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact row for lists (search results, favourites, admin queues).
class ListingTile extends StatelessWidget {
  const ListingTile({
    super.key,
    required this.listing,
    this.onTap,
    this.trailing,
    this.subtitle,
    this.showFavorite = true,
  });

  final Listing listing;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? subtitle;
  final bool showFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = Fmt.size(listing.size, listing.sizeUnit);
    return Card(
      child: InkWell(
        onTap: onTap ?? () => openListing(context, listing),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppImage(listing.coverImage, width: 104, height: 92, borderRadius: BorderRadius.circular(AppRadius.md)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            listing.priceLabel,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: AppColors.priceOf(context),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (listing.isVerified) const VerifiedBadge(compact: true),
                      ],
                    ),
                    Text(
                      listing.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        listing.category,
                        if (size.isNotEmpty) size,
                        if (listing.place.isNotEmpty) listing.place,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    if (subtitle != null) ...[const SizedBox(height: 6), subtitle!],
                  ],
                ),
              ),
              if (trailing != null)
                trailing!
              else if (showFavorite)
                FavoriteButton(listingId: listing.id, onImage: false),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal row of [ListingCard]s (featured, recommendations, similar).
class ListingCarousel extends StatelessWidget {
  const ListingCarousel({super.key, required this.listings});

  final List<Listing> listings;

  @override
  Widget build(BuildContext context) {
    // Card: 16:10 photo on a 272 px card plus three text lines.
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      height: 272 * 10 / 16 + 104 * textScale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
        itemCount: listings.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => ListingCard(listing: listings[i], width: 272),
      ),
    );
  }
}
