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
