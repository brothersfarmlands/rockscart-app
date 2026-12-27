import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import 'api.dart';
import 'razorpay_web_stub.dart' if (dart.library.js_interop) 'razorpay_web.dart';

/// Pays a placed order online through Razorpay Checkout (UPI, cards, netbanking).
///
/// The server creates the Razorpay order, the phone opens Razorpay's own payment screen, and the
/// signed result goes back to the server, which marks the order paid. Razorpay also tells the server
/// directly (webhook), so a payment still counts if the app is closed half-way.
class OnlinePayment {
  OnlinePayment(this.api);
  final Api api;

  /// Razorpay's checkout runs in the Android and iPhone apps and on the website.
  static bool get supported => kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  /// Stands in for Razorpay's payment screen in tests; null means the customer closed it.
  @visibleForTesting
  static Future<Map<String, String>?> Function(Map<String, Object?> options)? checkoutForTests;

  /// Returns normally when the server confirmed the payment; throws [ApiException] otherwise
  /// (code `payment_cancelled` when the customer closed the payment screen).
  Future<void> pay(String orderId, {String? phone, String? email, String? name}) async {
    if (!supported) throw ApiException(400, 'payment_unsupported', 'Online payment is not available on this device.');
    final start = (await api.post('/payments/razorpay/orders/$orderId')) as Map;
    final options = <String, Object?>{
      'key': start['keyId'],
      'order_id': start['razorpayOrderId'],
      'amount': start['amountPaise'],
      'currency': start['currency'] ?? 'INR',
      'name': 'RocksCart',
      'description': 'Order ${start['orderNumber'] ?? ''}',
      'prefill': {if (phone != null) 'contact': phone, if (email != null) 'email': email, if (name != null) 'name': name},
      'theme': {'color': '#2E7D32'},
    };
    final test = checkoutForTests;
    if (kIsWeb || test != null) {
      final r = await (test ?? openRazorpayWeb)(options);
      if (r == null) throw ApiException(400, 'payment_cancelled', 'Payment cancelled. You can pay from the order page.');
      await api.post('/payments/razorpay/orders/$orderId/verify', {
        'razorpayOrderId': r['razorpay_order_id']!.isEmpty ? start['razorpayOrderId'] : r['razorpay_order_id'],
        'razorpayPaymentId': r['razorpay_payment_id'],
        'razorpaySignature': r['razorpay_signature'],
      });
      return;
    }
    final done = Completer<PaymentSuccessResponse>();
    final rp = Razorpay();
    rp.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) => done.isCompleted ? null : done.complete(r));
    rp.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      if (done.isCompleted) return;
      final cancelled = r.code == Razorpay.PAYMENT_CANCELLED;
      done.completeError(ApiException(400, cancelled ? 'payment_cancelled' : 'payment_failed',
          cancelled ? 'Payment cancelled. You can pay from the order page.' : (r.message?.isNotEmpty == true ? r.message! : 'Payment failed. Please try again.')));
    });
    rp.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse _) {});
    try {
      rp.open(options);
      final r = await done.future;
      await api.post('/payments/razorpay/orders/$orderId/verify', {
        'razorpayOrderId': r.orderId ?? start['razorpayOrderId'],
        'razorpayPaymentId': r.paymentId,
        'razorpaySignature': r.signature,
      });
    } finally {
      rp.clear();
    }
  }
}
