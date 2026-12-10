import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:payhere_mobilesdk_flutter/payhere_mobilesdk_flutter.dart';

import '../config/app_config.dart';

enum PaymentResult { completed, dismissed, failed }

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

  Future<PaymentOutcome> payForVerification(String listingId) async {
    final result = await _functions
        .httpsCallable('createVerificationPayment')
        .call<Map<String, dynamic>>({'listingId': listingId});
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
