// Razorpay Checkout on the website: loads Razorpay's checkout.js and opens its payment window.
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

Future<void>? _loaded;

Future<void> _loadScript() => _loaded ??= () {
      if (globalContext.has('Razorpay')) return Future<void>.value();
      final done = Completer<void>();
      final doc = globalContext['document'] as JSObject;
      final script = doc.callMethod<JSObject>('createElement'.toJS, 'script'.toJS);
      script['src'] = 'https://checkout.razorpay.com/v1/checkout.js'.toJS;
      script['onload'] = (() => done.complete()).toJS;
      script['onerror'] = (() {
        _loaded = null;
        done.completeError(StateError('Could not load the payment window. Check your connection.'));
      }).toJS;
      (doc['head'] as JSObject).callMethod<JSAny?>('appendChild'.toJS, script);
      return done.future;
    }();

/// Opens Razorpay's payment window. Completes with the order id, payment id and signature,
/// or with null if the customer closed the window.
Future<Map<String, String>?> openRazorpayWeb(Map<String, Object?> options) async {
  await _loadScript();
  final result = Completer<Map<String, String>?>();
  final o = options.jsify() as JSObject;
  o['handler'] = ((JSObject r) {
    if (result.isCompleted) return;
    String v(String k) => (r[k] as JSString?)?.toDart ?? '';
    result.complete({
      'razorpay_order_id': v('razorpay_order_id'),
      'razorpay_payment_id': v('razorpay_payment_id'),
      'razorpay_signature': v('razorpay_signature'),
    });
  }).toJS;
  final modal = JSObject();
  modal['ondismiss'] = (() {
    if (!result.isCompleted) result.complete(null);
  }).toJS;
  o['modal'] = modal;
  final ctor = globalContext['Razorpay'] as JSFunction;
  ctor.callAsConstructor<JSObject>(o).callMethod<JSAny?>('open'.toJS);
  return result.future;
}
