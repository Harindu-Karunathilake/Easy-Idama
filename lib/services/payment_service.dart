import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:payhere_mobilesdk_flutter/payhere_mobilesdk_flutter.dart';

import '../config/app_config.dart';

enum PaymentResult { completed, dismissed, failed }

/// Feature a live listing for [days] (paid through PayHere).
class BoostPlan {
  const BoostPlan(this.days, this.priceLkr);
  final int days;
  final int priceLkr;

  /// Must match DEFAULT_BOOST_PLANS in functions/src/growth.js.
  static const defaults = [BoostPlan(7, 1500), BoostPlan(30, 4500)];
}

/// A prepaid pack of boost credits (one credit boosts a listing for 7 days).
class CreditPack {
  const CreditPack(this.credits, this.priceLkr);
  final int credits;
  final int priceLkr;

  /// Must match DEFAULT_CREDIT_PACKS in functions/src/market.js.
  static const defaults = [CreditPack(5, 6000), CreditPack(12, 12600), CreditPack(30, 27000)];
}

class PaymentOutcome {
  const PaymentOutcome(this.result, [this.message]);
  final PaymentResult result;
  final String? message;
}

/// Listing verification payments through PayHere. The amount and order are
/// created by a Cloud Function, and only PayHere's signed server notification
/// marks a payment as paid, so nothing here can be faked from the phone.
class PaymentService {
  PaymentService({FirebaseFunctions? functions, FirebaseFirestore? db})
    : _functions = functions ?? FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion),
      _db = db ?? FirebaseFirestore.instance;

  final FirebaseFunctions _functions;
  final FirebaseFirestore _db;

  /// Current fee (admins can change config/public.verificationFeeLkr).
  Future<int> verificationFee() async {
    try {
      final snap = await _db.collection('config').doc('public').get();
      final fee = snap.data()?['verificationFeeLkr'];
      if (fee is num && fee > 0) return fee.round();
    } catch (_) {}
    return AppConfig.defaultVerificationFeeLkr;
  }

  /// Boost options from config/public.boostPlans ({"7": 1500, "30": 4500}).
  /// The server always charges its own price for the chosen number of days.
  Future<List<BoostPlan>> boostPlans() async {
    try {
      final snap = await _db.collection('config').doc('public').get();
      final raw = snap.data()?['boostPlans'];
      if (raw is Map) {
        final plans = <BoostPlan>[];
        raw.forEach((k, v) {
          final days = int.tryParse('$k');
          if (days != null && days > 0 && v is num && v > 0) plans.add(BoostPlan(days, v.round()));
        });
        if (plans.isNotEmpty) return plans..sort((a, b) => a.days.compareTo(b.days));
      }
    } catch (_) {}
    return BoostPlan.defaults;
  }

  Future<Map<String, dynamic>> _config() async {
    try {
      return (await _db.collection('config').doc('public').get()).data() ?? const {};
    } catch (_) {
      return const {};
    }
  }

  /// Packs from config/public.creditPacks ([{credits, priceLkr}]).
  Future<List<CreditPack>> creditPacks() async {
    final raw = (await _config())['creditPacks'];
    if (raw is List) {
      final packs = raw
          .whereType<Map>()
          .map((m) => CreditPack((m['credits'] as num?)?.round() ?? 0, (m['priceLkr'] as num?)?.round() ?? 0))
          .where((p) => p.credits > 0 && p.priceLkr > 0)
          .toList();
      if (packs.isNotEmpty) return packs..sort((a, b) => a.credits.compareTo(b.credits));
    }
    return CreditPack.defaults;
  }

  /// Fee for a lawyer's document check (config/public.deedCheckFeeLkr).
  Future<int> deedCheckFee() async {
    final fee = (await _config())['deedCheckFeeLkr'];
    return fee is num && fee > 0 ? fee.round() : AppConfig.defaultDeedCheckFeeLkr;
  }

  Future<PaymentOutcome> payForCredits(int credits) => _checkout('createCreditsPayment', {'credits': credits});

  Future<PaymentOutcome> payForDeedCheck(String listingId, String note) =>
      _checkout('createDeedCheckPayment', {'listingId': listingId, 'note': note});

  Future<PaymentOutcome> payForVerification(String listingId) =>
      _checkout('createVerificationPayment', {'listingId': listingId});

  Future<PaymentOutcome> payForBoost(String listingId, int days) =>
      _checkout('createBoostPayment', {'listingId': listingId, 'days': days});

  Future<PaymentOutcome> _checkout(String function, Map<String, dynamic> args) async {
    final result = await _functions.httpsCallable(function).call<Map<String, dynamic>>(args);
    final payment = Map<String, dynamic>.from(result.data);

    final completer = Completer<PaymentOutcome>();
    PayHere.startPayment(
      payment,
      (paymentId) {
        if (!completer.isCompleted) completer.complete(const PaymentOutcome(PaymentResult.completed));
      },
      (error) {
        if (!completer.isCompleted) {
          completer.complete(PaymentOutcome(PaymentResult.failed, error.toString()));
        }
      },
      () {
        if (!completer.isCompleted) completer.complete(const PaymentOutcome(PaymentResult.dismissed));
      },
    );
    return completer.future;
  }
}
