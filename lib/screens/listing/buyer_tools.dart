import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/buyer_tools.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../l10n/l10n.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../services/payment_service.dart';
import '../../state/session.dart';
import '../auth/auth_guard.dart';
import '../professionals/professionals_screen.dart';

/// Card with a title row, used by all the buyer tools on a listing page.
class ToolCard extends StatelessWidget {
  const ToolCard({super.key, required this.icon, required this.title, required this.child, this.trailing});

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// "Rs 1.1M / perch · 12% below similar land in Galle (8 listings)".
class AreaPriceCard extends StatelessWidget {
  const AreaPriceCard({super.key, required this.listing, required this.comparables});

  final Listing listing;
  final Future<List<Listing>> comparables;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Listing>>(
      future: comparables,
      builder: (context, snap) {
        final insight = snap.hasData ? areaPriceInsight(listing, snap.data!) : null;
        if (insight == null) return const SizedBox.shrink();
        final theme = Theme.of(context);
        final diff = insight.differencePercent;
        final (String verdict, Color color) = insight.aboutAverage
            ? ('About the same as', theme.colorScheme.primary)
            : diff < 0
            ? ('${diff.abs().round()}% below', AppColors.verified)
            : ('${diff.round()}% above', AppColors.warning);
        final what = listing.category == 'Land' ? 'land' : '${listing.category.toLowerCase()}s';
        return ToolCard(
          icon: Icons.insights_outlined,
          title: context.l10n.toolAreaPrice,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: verdict,
                      style: TextStyle(color: color, fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: ' the typical price per perch for $what in ${listing.district}.'),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _Figure(label: 'This listing', value: '${Fmt.priceShort(insight.listingPerPerch)} / perch'),
                  ),
                  Expanded(
                    child: _Figure(label: 'Area median', value: '${Fmt.priceShort(insight.medianPerPerch)} / perch'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Based on ${insight.sampleSize} live listings on Easy Idama. Asking prices, not sale prices.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        Text(value, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

/// Monthly loan repayment estimate with adjustable deposit, rate and term.
class LoanCalculatorCard extends StatefulWidget {
  const LoanCalculatorCard({super.key, required this.price});

  final double price;

  @override
  State<LoanCalculatorCard> createState() => _LoanCalculatorCardState();
}

class _LoanCalculatorCardState extends State<LoanCalculatorCard> {
  double _depositPercent = 30;
  double _rate = 12;
  double _years = 15;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deposit = widget.price * _depositPercent / 100;
    final loan = widget.price - deposit;
    final monthly = monthlyRepayment(principal: loan, annualRatePercent: _rate, years: _years.round());
    return ToolCard(
      icon: Icons.calculate_outlined,
      title: context.l10n.toolLoan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${Fmt.price(monthly)} a month',
            style: theme.textTheme.titleLarge?.copyWith(color: AppColors.priceOf(context), fontWeight: FontWeight.w700),
          ),
          Text(
            'Loan of ${Fmt.priceShort(loan)} after a ${Fmt.priceShort(deposit)} deposit',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          _SliderRow(
            label: 'Deposit',
            value: '${_depositPercent.round()}%',
            slider: Slider(
              value: _depositPercent,
              min: 0,
              max: 90,
              divisions: 18,
              onChanged: (v) => setState(() => _depositPercent = v),
            ),
          ),
          _SliderRow(
            label: 'Interest',
            value: '${_rate.toStringAsFixed(1)}%',
            slider: Slider(value: _rate, min: 5, max: 25, divisions: 40, onChanged: (v) => setState(() => _rate = v)),
          ),
          _SliderRow(
            label: 'Years',
            value: '${_years.round()}',
            slider: Slider(value: _years, min: 1, max: 30, divisions: 29, onChanged: (v) => setState(() => _years = v)),
          ),
          Text(
            'An estimate only. Rates and terms depend on your bank; ask them for a quote.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({required this.label, required this.value, required this.slider});
  final String label;
  final String value;
  final Widget slider;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 64, child: Text(label)),
        Expanded(child: slider),
        SizedBox(
          width: 48,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// Stamp duty and notary fee on top of the asking price.
class TransferCostsCard extends StatefulWidget {
  const TransferCostsCard({super.key, required this.price});

  final double price;

  @override
  State<TransferCostsCard> createState() => _TransferCostsCardState();
}

class _TransferCostsCardState extends State<TransferCostsCard> {
  double _notary = 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final costs = transferCosts(widget.price, notaryPercent: _notary);
    Widget row(String label, double value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null),
          ),
          Text(Fmt.price(value), style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null),
        ],
      ),
    );
    return ToolCard(
      icon: Icons.receipt_long_outlined,
      title: context.l10n.toolTransferCosts,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row('Asking price', widget.price),
          row('Stamp duty (about 4%)', costs.stampDuty),
          row('Notary fee (${_notary.toStringAsFixed(1)}%)', costs.notaryFee),
          const Divider(),
          row('Total to budget', widget.price + costs.total, bold: true),
          Slider(
            value: _notary,
            min: 0.5,
            max: 2,
            divisions: 6,
            label: '${_notary.toStringAsFixed(1)}%',
            onChanged: (v) => setState(() => _notary = v),
          ),
          Text(
            'Stamp duty is 3% of the first Rs 100,000 and 4% of the rest in most provinces. '
            'Notary fees are agreed with your notary. Ask them for the exact figures.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Distance to the nearest towns, and map searches for schools, hospitals
/// and banks around the listing.
class NearbyCard extends StatelessWidget {
  const NearbyCard({super.key, required this.lat, required this.lng});

  final double lat;
  final double lng;

  Future<void> _search(String what) => launchUrl(
    Uri.parse('https://www.google.com/maps/search/${Uri.encodeComponent(what)}/@$lat,$lng,14z'),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final towns = nearestTowns(lat, lng);
    return ToolCard(
      icon: Icons.near_me_outlined,
      title: context.l10n.toolNearby,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (town, km) in towns)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Icon(Icons.location_city_outlined, size: 18, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(child: Text(town.name)),
                  Text(km < 1 ? 'Under 1 km' : '${km.toStringAsFixed(km < 10 ? 1 : 0)} km'),
                ],
              ),
            ),
          Text(
            'Straight-line distance to the town centre; by road is usually further.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (icon, label, query) in const [
                (Icons.school_outlined, 'Schools', 'schools'),
                (Icons.local_hospital_outlined, 'Hospitals', 'hospitals'),
                (Icons.account_balance_outlined, 'Banks', 'banks'),
                (Icons.local_grocery_store_outlined, 'Shops', 'supermarkets'),
              ])
                ActionChip(avatar: Icon(icon, size: 18), label: Text(label), onPressed: () => _search(query)),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Before you buy" steps a buyer can tick off. Ticks are kept on the device
/// per listing.
class BuyerChecklistCard extends StatefulWidget {
  const BuyerChecklistCard({super.key, required this.listingId});

  final String listingId;

  @override
  State<BuyerChecklistCard> createState() => _BuyerChecklistCardState();
}

class _BuyerChecklistCardState extends State<BuyerChecklistCard> {
  Set<String> _done = {};
  bool _expanded = false;

  String get _key => 'checklist.${widget.listingId}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _done = {...?p.getStringList(_key)});
    });
  }

  Future<void> _toggle(String id) async {
    setState(() => _done.contains(id) ? _done.remove(id) : _done.add(id));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, _done.toList());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _expanded ? buyerChecklist : buyerChecklist.take(3).toList();
    return ToolCard(
      icon: Icons.fact_check_outlined,
      title: context.l10n.toolChecklist,
      trailing: Text(
        '${_done.length}/${buyerChecklist.length}',
        style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final item in items)
            CheckboxListTile(
              value: _done.contains(item.id),
              onChanged: (_) => _toggle(item.id),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              dense: true,
              title: Text(item.title, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              subtitle: Text(item.detail),
            ),
          if (!_expanded)
            TextButton(
              onPressed: () => setState(() => _expanded = true),
              child: Text('Show all ${buyerChecklist.length} steps'),
            ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfessionalsScreen())),
            icon: const Icon(Icons.gavel_outlined, size: 18),
            label: Text(context.l10n.findProfessional),
          ),
        ],
      ),
    );
  }
}

/// Shown when Cloud Functions found a photo that is also in another seller's
/// listing.
class PhotoWarningBanner extends StatelessWidget {
  const PhotoWarningBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.report_gmailerrorred_rounded, color: scheme.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'A photo in this listing also appears in another seller\'s listing. '
              'Check the deed and meet the owner before paying anything.',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Plots of a subdivided block. The owner can mark plots as sold.
class PlotsTable extends StatelessWidget {
  const PlotsTable({super.key, required this.listing, required this.isOwner});

  final Listing listing;
  final bool isOwner;

  Future<void> _toggle(Plot plot, bool sold) async {
    final next = {...listing.soldPlots};
    sold ? next.add(plot.label) : next.remove(plot.label);
    try {
      await ListingService().setSoldPlots(listing.id, next.toList());
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final available = listing.availablePlots.length;
    return ToolCard(
      icon: Icons.grid_view_rounded,
      title: context.l10n.plotsTitle,
      trailing: Text('$available of ${listing.plots.length} available', style: theme.textTheme.labelMedium),
      child: Column(
        children: [
          for (final p in listing.plots)
            Builder(
              builder: (context) {
                final sold = listing.soldPlots.contains(p.label);
                final style = sold
                    ? TextStyle(color: theme.colorScheme.onSurfaceVariant, decoration: TextDecoration.lineThrough)
                    : null;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(flex: 3, child: Text(p.label, style: style)),
                      Expanded(
                        flex: 2,
                        child: Text(
                          p.perches == null
                              ? ''
                              : '${p.perches!.toStringAsFixed(p.perches! == p.perches!.roundToDouble() ? 0 : 1)} P',
                          style: style,
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          p.price == null ? '' : Fmt.priceShort(p.price),
                          style: (style ?? const TextStyle()).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (isOwner && listing.isLive)
                        Checkbox(value: sold, onChanged: (v) => _toggle(p, v ?? false))
                      else
                        SizedBox(width: 48, child: Text(sold ? 'Sold' : '', style: theme.textTheme.labelSmall)),
                    ],
                  ),
                );
              },
            ),
          if (isOwner && listing.isLive)
            Align(
              alignment: Alignment.centerRight,
              child: Text('Tick a plot when it is sold', style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}

/// Book a lawyer to check the deed and survey plan before paying an advance.
class DeedCheckCard extends StatelessWidget {
  const DeedCheckCard({super.key, required this.listing});

  final Listing listing;

  Future<void> _book(BuildContext context) async {
    if (!await requireAccount(context, reason: 'Sign in to book a document check.', verified: true)) return;
    if (!context.mounted) return;
    final payments = PaymentService();
    final fee = await payments.deedCheckFee();
    if (!context.mounted) return;
    final note = await promptText(
      context,
      title: 'Document check · ${Fmt.price(fee)}',
      hint: 'Anything the lawyer should look at? (optional)',
      confirmLabel: 'Continue to payment',
      required: false,
    );
    if (note == null) return;
    try {
      final outcome = await payments.payForDeedCheck(listing.id, note);
      if (outcome.result == PaymentResult.completed) {
        showSnack('Booked. We will match you with a lawyer and update you in Notifications.');
      } else if (outcome.result == PaymentResult.failed) {
        showSnack(outcome.message ?? 'Payment failed.', error: true);
      }
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = context.select<Session, bool>((s) => s.uid == listing.ownerId);
    if (mine) return const SizedBox.shrink();
    return ToolCard(
      icon: Icons.gavel_rounded,
      title: context.l10n.deedCheck,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'A lawyer from our directory checks the deed, survey plan and title history with the '
            'Land Registry and sends you a short report. Do this before you pay any advance.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: () => _book(context),
            icon: const Icon(Icons.fact_check_outlined),
            label: Text(context.l10n.deedCheck),
          ),
        ],
      ),
    );
  }
}
