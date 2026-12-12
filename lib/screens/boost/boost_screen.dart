import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../services/market_service.dart';
import '../../services/payment_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';

/// Pay to feature a live listing at the top of Home for 7 or 30 days.
class BoostScreen extends StatefulWidget {
  const BoostScreen({super.key, required this.listingId});

  final String listingId;

  @override
  State<BoostScreen> createState() => _BoostScreenState();
}

class _BoostScreenState extends State<BoostScreen> {
  final _payments = PaymentService();
  late final Stream<Listing?> _listing = ListingService().watch(widget.listingId);
  late Future<List<BoostPlan>> _plans = _payments.boostPlans();
  int? _days;
  bool _paying = false;

  Future<void> _pay(int days) async {
    setState(() => _paying = true);
    try {
      final outcome = await _payments.payForBoost(widget.listingId, days);
      switch (outcome.result) {
        case PaymentResult.completed:
          showSnack('Payment received. Your listing will be featured within a minute.');
        case PaymentResult.dismissed:
          showSnack('Payment cancelled. You have not been charged.');
        case PaymentResult.failed:
          showSnack(outcome.message ?? 'The payment did not go through.', error: true);
      }
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _useCredit() async {
    setState(() => _paying = true);
    try {
      final until = await MarketService().useBoostCredit(widget.listingId);
      showSnack('Boosted until ${Fmt.date(until)}. One credit used.');
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final credits = context.select<Session, int>((s) => s.profile?.boostCredits ?? 0);
    return Scaffold(
      appBar: AppBar(title: const Text('Boost your listing')),
      body: StreamBuilder<Listing?>(
        stream: _listing,
        builder: (context, snap) {
          final listing = snap.data;
          if (listing == null) {
            return snap.connectionState == ConnectionState.waiting
                ? const Center(child: CircularProgressIndicator())
                : const EmptyState(icon: Icons.search_off_rounded, title: 'Listing not found');
          }
          return FutureBuilder<List<BoostPlan>>(
            future: _plans,
            builder: (context, plansSnap) {
              if (plansSnap.hasError) {
                return ErrorState(onRetry: () => setState(() => _plans = _payments.boostPlans()));
              }
              if (!plansSnap.hasData) return const Center(child: CircularProgressIndicator());
              final plans = plansSnap.data!;
              final selected = _days ?? plans.first.days;
              final plan = plans.firstWhere((p) => p.days == selected, orElse: () => plans.first);
              return ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.page, 12, AppSpacing.page, AppSpacing.xl),
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.featured.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.rocket_launch_outlined, size: 44, color: AppColors.featured),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Get seen by more buyers',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    listing.title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Boosted listings come first in the Featured row at the top of Home, and the listing page shows a Featured tag.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (listing.isBoosted) ...[
                    const SizedBox(height: 12),
                    Card(
                      color: AppColors.featured.withValues(alpha: 0.1),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'Boosted until ${Fmt.date(listing.boostedUntil)}. Buying again adds the days on top.',
                        ),
                      ),
                    ),
                  ],
                  if (credits > 0) ...[
                    const SizedBox(height: 16),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.bolt_rounded, color: AppColors.featured),
                        title: Text('You have $credits boost credits'),
                        subtitle: const Text('One credit features this listing for 7 days.'),
                        trailing: FilledButton(
                          onPressed: _paying || !listing.isLive ? null : _useCredit,
                          child: const Text('Use 1'),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  for (final p in plans)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        side: BorderSide(
                          color: p.days == selected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                          width: p.days == selected ? 2 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        onTap: () => setState(() => _days = p.days),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(
                                p.days == selected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Text('${p.days} days', style: theme.textTheme.titleSmall)),
                              Text(Fmt.price(p.priceLkr), style: theme.textTheme.titleSmall),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (!listing.isLive)
                    Text(
                      'Only live listings can be boosted. Wait for our team to approve this one.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.error),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _paying ? null : () => _pay(plan.days),
                      icon: _paying
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.lock_outline_rounded),
                      label: Text('Pay ${Fmt.price(plan.priceLkr)} securely'),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Card, eZ Cash, mCash and bank payments by PayHere. Easy Idama never sees your card details.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
