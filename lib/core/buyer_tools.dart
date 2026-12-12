import 'dart:math' as math;

import '../models/listing.dart';

/// Monthly repayment for a loan with fixed interest (standard amortisation):
/// P × r / (1 − (1 + r)^−n), where r is the monthly rate and n the months.
double monthlyRepayment({required double principal, required double annualRatePercent, required int years}) {
  if (principal <= 0 || years <= 0) return 0;
  final n = years * 12;
  final r = annualRatePercent / 100 / 12;
  if (r <= 0) return principal / n;
  return principal * r / (1 - math.pow(1 + r, -n));
}

/// Costs on top of the price when buying: stamp duty (3% of the first
/// Rs 100,000 and 4% of the rest, the usual provincial rate) and an estimate
/// of the notary's fee. Rates differ by province and notary.
class TransferCosts {
  const TransferCosts({required this.stampDuty, required this.notaryFee});

  final double stampDuty;
  final double notaryFee;

  double get total => stampDuty + notaryFee;
}

TransferCosts transferCosts(double price, {double notaryPercent = 1}) {
  if (price <= 0) return const TransferCosts(stampDuty: 0, notaryFee: 0);
  final stamp = price <= 100000 ? price * 0.03 : 3000 + (price - 100000) * 0.04;
  return TransferCosts(stampDuty: stamp, notaryFee: price * notaryPercent / 100);
}

/// How a listing's price per perch compares with similar live listings in the
/// same district and category.
class AreaPriceInsight {
  const AreaPriceInsight({required this.medianPerPerch, required this.listingPerPerch, required this.sampleSize});

  final double medianPerPerch;
  final double listingPerPerch;
  final int sampleSize;

  /// Positive when the listing is dearer than the area, negative when cheaper.
  double get differencePercent => (listingPerPerch - medianPerPerch) / medianPerPerch * 100;

  /// Within ±5 % counts as "about the same".
  bool get aboutAverage => differencePercent.abs() < 5;
}

/// Needs at least [minSample] other priced listings with a land size, so one
/// odd listing can't skew the comparison. Uses the median, not the mean.
AreaPriceInsight? areaPriceInsight(Listing listing, Iterable<Listing> others, {int minSample = 3}) {
  final own = _perPerch(listing);
  if (own == null) return null;
  final values =
      others
          .where((o) => o.id != listing.id && o.category == listing.category && o.district == listing.district)
          .map(_perPerch)
          .whereType<double>()
          .toList()
        ..sort();
  if (values.length < minSample) return null;
  final mid = values.length ~/ 2;
  final median = values.length.isOdd ? values[mid] : (values[mid - 1] + values[mid]) / 2;
  if (median <= 0) return null;
  return AreaPriceInsight(medianPerPerch: median, listingPerPerch: own, sampleSize: values.length);
}

double? _perPerch(Listing l) {
  final perches = l.perches;
  if (l.price <= 0 || perches == null || perches <= 0) return null;
  return l.price / perches;
}

/// A town used for "distance to town" on listings.
class Town {
  const Town(this.name, this.lat, this.lng);
  final String name;
  final double lat;
  final double lng;
}

/// District capitals and other main towns (approximate town-centre points).
const sriLankaTowns = <Town>[
  Town('Colombo', 6.9271, 79.8612),
  Town('Sri Jayawardenepura Kotte', 6.8868, 79.9187),
  Town('Moratuwa', 6.7730, 79.8816),
  Town('Negombo', 7.2083, 79.8358),
  Town('Gampaha', 7.0917, 79.9999),
  Town('Kalutara', 6.5854, 79.9607),
  Town('Panadura', 6.7132, 79.9026),
  Town('Horana', 6.7159, 80.0626),
  Town('Avissawella', 6.9553, 80.2049),
  Town('Kandy', 7.2906, 80.6337),
  Town('Matale', 7.4675, 80.6234),
  Town('Dambulla', 7.8742, 80.6511),
  Town('Nuwara Eliya', 6.9497, 80.7891),
  Town('Hatton', 6.8916, 80.5955),
  Town('Galle', 6.0535, 80.2210),
  Town('Hikkaduwa', 6.1395, 80.1063),
  Town('Ambalangoda', 6.2355, 80.0538),
  Town('Matara', 5.9549, 80.5550),
  Town('Tangalle', 6.0243, 80.7941),
  Town('Hambantota', 6.1241, 81.1185),
  Town('Embilipitiya', 6.3439, 80.8489),
  Town('Ratnapura', 6.6828, 80.3992),
  Town('Kegalle', 7.2513, 80.3464),
  Town('Kurunegala', 7.4863, 80.3623),
  Town('Kuliyapitiya', 7.4688, 80.0401),
  Town('Chilaw', 7.5758, 79.7953),
  Town('Puttalam', 8.0362, 79.8283),
  Town('Anuradhapura', 8.3114, 80.4037),
  Town('Polonnaruwa', 7.9403, 81.0188),
  Town('Badulla', 6.9934, 81.0550),
  Town('Bandarawela', 6.8259, 80.9982),
  Town('Monaragala', 6.8728, 81.3507),
  Town('Ampara', 7.2975, 81.6820),
  Town('Batticaloa', 7.7310, 81.6747),
  Town('Trincomalee', 8.5874, 81.2152),
  Town('Vavuniya', 8.7514, 80.4971),
  Town('Mannar', 8.9810, 79.9044),
  Town('Kilinochchi', 9.3803, 80.3770),
  Town('Mullaitivu', 9.2671, 80.8142),
  Town('Jaffna', 9.6615, 80.0255),
];

/// Straight-line ("as the crow flies") distance in kilometres.
double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * earthRadiusKm * math.asin(math.sqrt(a));
}

/// The [count] closest towns to a point, nearest first.
List<(Town, double)> nearestTowns(double lat, double lng, {int count = 3}) {
  final list = [for (final t in sriLankaTowns) (t, distanceKm(lat, lng, t.lat, t.lng))]
    ..sort((a, b) => a.$2.compareTo(b.$2));
  return list.take(count).toList();
}

/// Steps a buyer should take before paying for land or a house in Sri Lanka.
class ChecklistItem {
  const ChecklistItem(this.id, this.title, this.detail);
  final String id;
  final String title;
  final String detail;
}

const buyerChecklist = <ChecklistItem>[
  ChecklistItem(
    'visit',
    'Visit the property and the neighbours',
    'Walk the boundaries, check access roads, water and power, and ask neighbours about disputes or flooding.',
  ),
  ChecklistItem(
    'deed',
    'Check the deed and title at the Land Registry',
    'Ask a lawyer or notary to search the folios for at least 30 years of title, and for mortgages or seizures.',
  ),
  ChecklistItem(
    'plan',
    'Match the survey plan to the land',
    'A licensed surveyor can confirm the boundaries and extent on the ground match the plan and deed.',
  ),
  ChecklistItem(
    'street',
    'Get the street line and non-vesting certificates',
    'From the local council (Pradeshiya Sabha, UC or MC): road widening plans, and that the land is not vested in the state.',
  ),
  ChecklistItem(
    'approvals',
    'Check approvals for buildings',
    'For houses: approved building plan and Certificate of Conformity (COC). For land: zoning and building limits.',
  ),
  ChecklistItem(
    'rates',
    'Confirm rates and taxes are paid',
    'Ask the local council for assessment tax receipts and confirm nothing is owed.',
  ),
  ChecklistItem(
    'payment',
    'Pay only when the deed is signed',
    'Pay through your bank or the notary on transfer. Never send an advance to "hold" a property.',
  ),
];
