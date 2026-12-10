import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../services/payment_service.dart';
import '../../widgets/common.dart';
import '../sell/listing_form_screen.dart';

/// Explains the Verified badge and takes the one-time fee through PayHere.
class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key, required this.listingId});

  final String listingId;

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final _listings = ListingService();
  final _payments = PaymentService();
  late final Stream<Listing?> _listing = _listings.watch(widget.listingId);
  late Future<(int, ListingDocuments)> _info = _loadInfo();
  bool _paying = false;

  Future<(int, ListingDocuments)> _loadInfo() async {
    final results = await Future.wait([
      _payments.verificationFee(),
      _listings.getDocuments(widget.listingId),
    ]);
    return (results[0] as int, results[1] as ListingDocuments);
  }

  Future<void> _pay() async {
    setState(() => _paying = true);
    try {
      final outcome = await _payments.payForVerification(widget.listingId);
      switch (outcome.result) {
        case PaymentResult.completed:
          showSnack('Payment received. Our team will check your documents within 2 working days.');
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Get verified')),
      body: StreamBuilder<Listing?>(
        stream: _listing,
        builder: (context, snap) {
          final listing = snap.data;
          if (listing == null) {
            return snap.connectionState == ConnectionState.waiting
                ? const Center(child: CircularProgressIndicator())
                : const EmptyState(icon: Icons.search_off_rounded, title: 'Listing not found');
          }
          return FutureBuilder<(int, ListingDocuments)>(
            future: _info,
            builder: (context, info) {
              if (info.hasError) {
                return ErrorState(onRetry: () => setState(() => _info = _loadInfo()));
              }
              if (!info.hasData) return const Center(child: CircularProgressIndicator());
              final (fee, docs) = info.data!;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.verified.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.verified_rounded, size: 48, color: AppColors.verified),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Stand out with the Verified badge',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    listing.title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  const _Benefit(Icons.fact_check_outlined, 'We check your deed and survey plan',
                      'Our team compares the documents with the listing details.'),
                  const _Benefit(Icons.verified_outlined, 'Verified badge on your listing',
                      'Shown on search results, the map and your listing page.'),
                  const _Benefit(Icons.trending_up_rounded, 'More serious enquiries',
                      'Buyers can filter to show verified listings only.'),
                  const SizedBox(height: 8),
                  _StatusCard(listing: listing, hasDeed: docs.hasDeed, fee: fee),
                  const SizedBox(height: 20),
                  ..._actions(listing, docs, fee),
                  const SizedBox(height: 20),
                  Text(
                    'Verification confirms the documents you uploaded match the listing. It is not a legal '
                    'title search. Buyers should still check the deed at the Land Registry with a notary '
                    'or lawyer before paying. Fees are refunded if we cannot complete the check.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  List<Widget> _actions(Listing listing, ListingDocuments docs, int fee) {
    switch (listing.verificationStatus) {
      case VerificationStatus.verified:
      case VerificationStatus.pendingReview:
        return [
          OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ];
      case VerificationStatus.none:
      case VerificationStatus.rejected:
        if (!docs.hasDeed) {
          return [
            FilledButton.icon(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ListingFormScreen(existing: listing)),
                );
                if (mounted) setState(() => _info = _loadInfo());
              },
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Upload your deed first'),
            ),
          ];
        }
        return [
          FilledButton.icon(
            onPressed: _paying ? null : _pay,
            icon: _paying
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.lock_outline_rounded),
            label: Text('Pay ${Fmt.price(fee)} securely'),
          ),
          const SizedBox(height: 8),
          Text(
            'Card, eZ Cash, mCash and bank payments by PayHere. Easy Idama never sees your card details.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ];
    }
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.icon, this.title, this.body);

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(body, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.listing, required this.hasDeed, required this.fee});

  final Listing listing;
  final bool hasDeed;
  final int fee;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color, String text) = switch (listing.verificationStatus) {
      VerificationStatus.verified => (Icons.verified_rounded, AppColors.verified, 'This listing is verified.'),
      VerificationStatus.pendingReview => (
          Icons.hourglass_top_rounded,
          AppColors.warning,
          'Payment received. Our team is checking your documents (usually within 2 working days).',
        ),
      VerificationStatus.rejected => (
          Icons.error_outline_rounded,
          AppColors.danger,
          'We could not verify the documents'
              '${(listing.verificationNote ?? '').isEmpty ? '.' : ': ${listing.verificationNote}'} '
              'Upload clearer copies and try again.',
        ),
      VerificationStatus.none => hasDeed
          ? (Icons.check_circle_outline_rounded, AppColors.verified, 'Deed uploaded. One-time fee: ${Fmt.price(fee)}.')
          : (Icons.upload_file_outlined, AppColors.warning, 'Upload the deed (and survey plan if you have it) to continue.'),
    };
    return Card(
      color: color.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
