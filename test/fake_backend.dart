import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rockscart/api.dart';
import 'package:rockscart/catalogue.dart';
import 'package:rockscart/payments.dart';
import 'package:rockscart/store.dart';

/// Real API responses saved from a running backend (see test/fixtures/README.md).
dynamic fixture(String name) => jsonDecode(File('test/fixtures/$name.json').readAsStringSync());

/// Loads the catalogue from the fixtures. Photos are left blank so tests never touch the network.
void loadCatalogueFixtures() => Catalogue.loadFromApi(
      categories: fixture('categories') as List,
      products: (fixture('products') as Map)['items'] as List,
      banners: fixture('banners_home') as List,
      dealBanners: fixture('banners_deals') as List,
      config: (fixture('config') as Map).cast<String, dynamic>(),
      coupons: fixture('coupons') as List,
      media: (_) => '',
    );

/// The catalogue with only [left] grams of one product in stock.
void stockLeft(String slug, int left) {
  final items = ((fixture('products') as Map)['items'] as List).cast<Map<String, dynamic>>();
  final p = items.firstWhere((p) => p['slug'] == slug);
  p['available'] = left;
  p['inStock'] = left > 0;
  for (final v in (p['variants'] as List).cast<Map<String, dynamic>>()) {
    final parts = (v['label'] as String).split(' ');
    final grams = int.parse(parts.first) * (parts.last == 'kg' ? 1000 : 1);
    v['stockUsage'] = grams;
    v['maxQuantity'] = (left ~/ grams).clamp(0, 50);
  }
  Catalogue.loadFromApi(
    categories: fixture('categories') as List,
    products: items,
    banners: fixture('banners_home') as List,
    dealBanners: fixture('banners_deals') as List,
    config: (fixture('config') as Map).cast<String, dynamic>(),
    coupons: fixture('coupons') as List,
    media: (_) => '',
  );
}

/// A small in-memory RocksCart API with the same routes and response shapes as the real one,
/// for widget and store tests. Prices, delivery fee and coupons follow the fixtures.
class FakeBackend {
  FakeBackend() {
    OnlinePayment.checkoutForTests = (options) async => payNow
        ? {'razorpay_order_id': '${options['order_id']}', 'razorpay_payment_id': 'pay_1', 'razorpay_signature': 'signed'}
        : null;
    for (final p in ((fixture('products') as Map)['items'] as List).cast<Map<String, dynamic>>()) {
      for (final v in (p['variants'] as List).cast<Map<String, dynamic>>()) {
        _variants[v['id'] as String] = (product: p, variant: v);
      }
    }
  }

  final Map<String, ({Map<String, dynamic> product, Map<String, dynamic> variant})> _variants = {};
  final Map<String, dynamic> config = (fixture('config') as Map).cast<String, dynamic>();
  final List<Map<String, dynamic>> coupons = (fixture('coupons') as List).cast<Map<String, dynamic>>();

  String otp = '1234';
  bool signedIn = false;
  bool offline = false;

  /// What the customer does on Razorpay's screen: pay, or close it.
  bool payNow = true;

  /// Delivery areas, in the shape of GET /delivery-areas.
  static const societyId = '00000000-0000-4000-9000-000000000011';
  final List<Map<String, dynamic>> areas = [
    {
      'id': '00000000-0000-4000-9000-000000000001', 'name': 'Sector 88',
      'societies': [{'id': societyId, 'name': 'Green Heights'}, {'id': '00000000-0000-4000-9000-000000000012', 'name': 'River Park'}],
    },
    {
      'id': '00000000-0000-4000-9000-000000000002', 'name': 'Sector 89',
      'societies': [{'id': '00000000-0000-4000-9000-000000000021', 'name': 'Palm Court'}],
    },
  ];

  /// The server is restarting: every request gets a 503.
  bool restarting = false;

  /// The next request is carried out, but its reply never reaches the app.
  bool loseNextReply = false;
  /// The code "sent" to [emailCodeFor]; shown in the reply while the server has no email provider.
  static const emailCode = '4826';
  String? emailCodeFor;
  bool showEmailCode = true;
  Map<String, dynamic> profile = {'id': 'u1', 'phone': '+919876543210', 'email': 'asha@example.com', 'name': 'Asha Verma', 'roles': ['customer']};
  Map<String, dynamic> prefs = {'theme': 'light', 'orderUpdates': true, 'offers': true, 'newProducts': true, 'promotions': true, 'whatsappOptIn': false, 'societyId': null};
  final List<Map<String, dynamic>> addresses = [];
  final List<String> wishlist = [];
  final List<Map<String, dynamic>> orders = [];
  final List<Map<String, dynamic>> notifications = [];
  final List<String> calls = [];
  int _ids = 0;
  int _orderNo = 101;
  final Map<String, Map<String, dynamic>> _byIdempotencyKey = {};

  String _id() => '00000000-0000-4000-8000-${(++_ids).toString().padLeft(12, '0')}';

  /// Adds a saved address, as if the customer had one already.
  /// An [old] one was saved before customers chose their society.
  Map<String, dynamic> addAddress({String label = 'Home', bool isDefault = true, bool old = false}) {
    final a = {
      'id': _id(), 'label': label, 'recipientName': 'Asha Verma', 'phone': '+919876543210', 'house': 'Tower B, 204', 'landmark': null,
      if (old) ...{'street': 'Neher Park', 'city': 'Faridabad', 'state': 'Haryana', 'pincode': '121002', 'societyId': null, 'society': null, 'sector': null, 'canDeliver': false}
      else ..._area(societyId),
      'latitude': null, 'longitude': null, 'isDefault': isDefault || addresses.isEmpty,
    };
    addresses.add(a);
    return a;
  }

  /// What the server fills in from the chosen society.
  Map<String, dynamic> _area(Object? id) {
    if (id == null) throw _Err(400, 'area_required', 'Please choose your sector and society.');
    for (final s in areas) {
      for (final y in (s['societies'] as List).cast<Map>()) {
        if (y['id'] == id) {
          return {
            'societyId': id, 'society': y['name'], 'sector': s['name'], 'street': '${y['name']}, ${s['name']}',
            'city': 'Faridabad', 'state': 'Haryana', 'pincode': null, 'canDeliver': true,
          };
        }
      }
    }
    throw _Err(400, 'area_unavailable', "We don't deliver in your area yet.");
  }

  List<Map<String, dynamic>> get _charges => [
        if ((config['handlingFeePaise'] as int) > 0) {'name': 'Handling fee', 'amountPaise': config['handlingFeePaise']},
        ...(config['extraCharges'] as List).cast<Map<String, dynamic>>(),
      ];

  /// Adds an order the customer placed earlier.
  Map<String, dynamic> addOrder({required String status, required DateTime placedAt, Map<String, int> items = const {'tomato': 1}, String? riderName}) {
    final lines = <Map<String, dynamic>>[];
    items.forEach((slug, qty) {
      final v = _variants.values.firstWhere((x) => x.product['slug'] == slug);
      lines.add(_line(v.variant['id'] as String, qty, false));
    });
    final sub = lines.fold<int>(0, (s, l) => s + (l['unitPricePaise'] as int) * (l['quantity'] as int));
    final fee = _fee(sub);
    final o = _order(lines, sub, fee, 0, null, placedAt, status, addresses.isEmpty ? addAddress() : addresses.first);
    if (riderName != null) o['rider'] = {'name': riderName, 'phone': '+919811122233'};
    orders.insert(0, o);
    return o;
  }

  int _fee(int sub) => sub == 0 || sub >= (config['freeDeliveryMinPaise'] as int) ? 0 : config['deliveryFeePaise'] as int;

  Map<String, dynamic> _line(String variantId, int qty, bool later) {
    final v = _variants[variantId]!;
    return {
      'id': _id(), 'productId': v.product['id'], 'productSlug': v.product['slug'], 'variantId': variantId, 'name': v.product['name'],
      'variantLabel': v.variant['label'], 'unitPricePaise': v.variant['pricePaise'], 'unitMrpPaise': v.variant['mrpPaise'],
      'quantity': qty, 'addedLater': later, 'image': null,
    };
  }

  Map<String, dynamic> _order(List<Map<String, dynamic>> lines, int sub, int fee, int discount, String? coupon, DateTime at, String status, Map<String, dynamic> addr) {
    final charges = _charges;
    final total = sub + fee + charges.fold<int>(0, (s, c) => s + (c['amountPaise'] as int)) - discount;
    final until = at.toUtc().add(Duration(minutes: config['addItemsWindowMinutes'] as int));
    return {
      'id': _id(), 'number': '${_orderNo++}', 'status': status, 'placedAt': at.toUtc().toIso8601String(),
      'deliveredAt': null, 'cancelledAt': null, 'address': Map.of(addr)..remove('id')..remove('isDefault'), 'items': lines,
      'addItemsUntil': until.toIso8601String(),
      'canAddItems': status != 'delivered' && status != 'cancelled' && DateTime.now().toUtc().isBefore(until),
      'bill': {'subtotalPaise': sub, 'deliveryFeePaise': fee, 'discountPaise': discount, 'charges': charges, 'totalPaise': total, 'couponCode': coupon},
      'payments': [{'method': 'upi', 'status': 'paid', 'amountPaise': total, 'forAddedItems': false}],
      'timeline': [{'status': 'placed', 'at': at.toUtc().toIso8601String()}],
      'rider': null, 'refund': null, 'pendingAddition': null,
    };
  }

  /// A Store wired to this fake backend.
  Store store() => Store(api: Api(baseUrl: 'http://api.test', client: client(), tokens: MemoryTokenStore(signedIn ? 'refresh-1' : null)));

  http.Client client() => MockClient((req) async {
        if (offline) throw const SocketException('offline');
        final path = req.url.path.replaceFirst('/v1', '');
        calls.add('${req.method} $path');
        if (restarting) return http.Response('Service Unavailable', 503);
        final body = req.body.isEmpty ? const <String, dynamic>{} : (jsonDecode(req.body) as Map).cast<String, dynamic>();
        try {
          final reply = _json(200, _route(req.method, path, req.url.queryParameters, body, req.headers));
          if (loseNextReply && path != '/me/live') {
            loseNextReply = false;
            throw const SocketException('reply lost');
          }
          return reply;
        } on SocketException {
          rethrow;
        } on _Err catch (e) {
          return _json(e.status, {'error': {'code': e.code, 'message': e.message}});
        } catch (e, st) {
          // A bug in the fake itself: fail loudly rather than look like a network error.
          return _json(500, {'error': {'code': 'fake_backend_bug', 'message': '$e\n$st'}});
        }
      });

  http.Response _json(int status, Object? body) =>
      http.Response.bytes(body == null ? const [] : utf8.encode(jsonEncode(body)), body == null && status == 200 ? 204 : status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Object? _route(String method, String path, Map<String, String> query, Map<String, dynamic> body, Map<String, String> headers) {
    final seg = path.split('/').where((s) => s.isNotEmpty).toList();
    bool needAuth() {
      if (!signedIn || headers['authorization'] == null) throw _Err(401, 'unauthorized', 'Please sign in again.');
      return true;
    }

    switch ((method, seg.isEmpty ? '' : seg.first)) {
      case ('GET', 'categories'):
        return fixture('categories');
      case ('GET', 'products'):
        return fixture('products');
      case ('GET', 'banners'):
        return fixture(query['placement'] == 'deals' ? 'banners_deals' : 'banners_home');
      case ('GET', 'config'):
        return config;
      case ('GET', 'delivery-areas'):
        return areas;
      case ('GET', 'coupons'):
        return coupons;
      case ('POST', 'chat'):
        return {'text': 'Delivery is free on orders above ₹199.', 'links': [{'label': 'My Deals', 'screen': 'deals'}], 'products': []};
      case ('POST', 'auth'):
        return _auth(seg.skip(1).join('/'), body);
    }
    needAuth();
    if (seg.first == 'me') return _me(method, seg.skip(1).toList(), body);
    if (seg.first == 'orders') return _orders(method, seg.skip(1).toList(), body, headers);
    if (seg.first == 'payments') return _payments(seg.skip(1).toList());
    throw _Err(404, 'not_found', 'Not found.');
  }

  Map<String, dynamic> _tokens() => {'accessToken': 'access-${++_ids}', 'refreshToken': 'refresh-$_ids', 'expiresInSeconds': 900, 'profile': profile};

  Object? _auth(String action, Map<String, dynamic> body) {
    switch (action) {
      case 'otp/request':
        return {'sent': true, 'expiresInSeconds': 300, 'resendInSeconds': 30, 'devCode': otp};
      case 'otp/verify':
        if (body['code'] != otp) throw _Err(400, 'otp_invalid', 'That code is incorrect or has expired.');
        signedIn = true;
        profile = {...profile, 'phone': '+91${body['phone']}'};
        if (body['whatsappOptIn'] is bool) prefs['whatsappOptIn'] = body['whatsappOptIn'];
        return _tokens();
      case 'refresh':
        if (!signedIn) throw _Err(401, 'unauthorized', 'Please sign in again.');
        return _tokens();
      case 'logout':
        signedIn = false;
        return null;
    }
    throw _Err(404, 'not_found', 'Not found.');
  }

  Object? _me(String method, List<String> seg, Map<String, dynamic> body) {
    final what = seg.isEmpty ? '' : seg.first;
    switch ((method, what)) {
      case ('GET', ''):
        return profile;
      case ('PATCH', ''):
        profile = {...profile, ...body};
        return profile;
      case ('POST', 'email'):
        emailCodeFor = body['email'] as String;
        return {'sent': true, 'expiresInSeconds': 300, 'resendInSeconds': 30, if (showEmailCode) 'devCode': emailCode};
      case ('PUT', 'email'):
        if (body['code'] != emailCode || body['email'] != emailCodeFor) throw _Err(400, 'otp_invalid', 'That code is incorrect or has expired.');
        profile = {...profile, 'email': body['email'], 'emailVerified': true};
        return profile;
      case ('POST', 'live'):
        return null;
      case ('GET', 'preferences'):
        return prefs;
      case ('PATCH', 'preferences'):
        if (body['societyId'] != null) _area(body['societyId']);
        prefs = {...prefs, ...body};
        return prefs;
      case ('PUT', 'area-request'):
        prefs = {...prefs, 'areaRequest': body};
        return body;
      case ('GET', 'addresses'):
        return addresses;
      case ('POST', 'addresses'):
        final a = {'id': _id(), ...body, ..._area(body['societyId']), 'phone': '+91${body['phone']}', 'landmark': body['landmark'], 'latitude': null, 'longitude': null};
        final makeDefault = body['isDefault'] == true || addresses.isEmpty;
        if (makeDefault) {
          for (final x in addresses) {
            x['isDefault'] = false;
          }
        }
        a['isDefault'] = makeDefault;
        addresses.add(a);
        return a;
      case ('PUT', 'addresses'):
        final a = addresses.firstWhere((x) => x['id'] == seg[1], orElse: () => throw _Err(404, 'not_found', 'Address not found.'));
        if (body['isDefault'] == true) {
          for (final x in addresses) {
            x['isDefault'] = false;
          }
        }
        final wasDefault = a['isDefault'] as bool;
        a.addAll({...body, ..._area(body['societyId']), 'phone': '+91${body['phone']}'});
        a['isDefault'] = wasDefault || body['isDefault'] == true;
        return a;
      case ('DELETE', 'addresses'):
        final gone = addresses.firstWhere((x) => x['id'] == seg[1]);
        addresses.remove(gone);
        if (gone['isDefault'] == true && addresses.isNotEmpty) addresses.last['isDefault'] = true;
        return null;
      case ('GET', 'wishlist'):
        final items = ((fixture('products') as Map)['items'] as List).cast<Map<String, dynamic>>();
        return [for (final id in wishlist) items.firstWhere((p) => p['id'] == id)];
      case ('PUT', 'wishlist'):
        if (!wishlist.contains(seg[1])) wishlist.insert(0, seg[1]);
        return null;
      case ('DELETE', 'wishlist'):
        wishlist.remove(seg[1]);
        return null;
      case ('GET', 'notifications'):
        return {'unread': notifications.where((n) => n['read'] != true).length, 'items': notifications};
      case ('POST', 'notifications'):
        for (final n in notifications) {
          n['read'] = true;
        }
        return null;
    }
    throw _Err(404, 'not_found', 'Not found.');
  }

  ({int sub, int fee, int discount, String? coupon}) _price(List items, String? code, {bool adding = false}) {
    var sub = 0;
    for (final i in items.cast<Map>()) {
      final v = _variants[i['variantId']];
      if (v == null) throw _Err(409, 'items_unavailable', 'Some items are no longer available.');
      if ((i['quantity'] as int) > (v.variant['maxQuantity'] as int)) throw _Err(409, 'insufficient_stock', 'Only a few left of ${v.product['name']}.');
      sub += (v.variant['pricePaise'] as int) * (i['quantity'] as int);
    }
    var discount = 0;
    if (code != null && !adding) {
      final c = coupons.where((c) => c['code'] == code).firstOrNull;
      if (c == null) throw _Err(400, 'coupon_invalid', 'This coupon code is not valid.');
      if (sub < (c['minOrderPaise'] as int)) throw _Err(400, 'coupon_min_order', 'Add more items to use this coupon.');
      if (c['firstOrderOnly'] == true && orders.isNotEmpty) throw _Err(400, 'coupon_first_order_only', 'This coupon is only for your first order.');
      if (c['kind'] == 'percent') {
        discount = (sub * (c['value'] as int) / 100).round();
        final max = c['maxDiscountPaise'] as int?;
        if (max != null && discount > max) discount = max;
      } else {
        discount = c['value'] as int;
      }
    }
    return (sub: sub, fee: adding ? 0 : _fee(sub), discount: discount, coupon: adding ? null : code);
  }

  /// Razorpay start and verify, for an order or for items added to it.
  Object? _payments(List<String> seg) {
    final o = orders.firstWhere((o) => o['id'] == seg[2], orElse: () => throw _Err(404, 'not_found', 'Order not found.'));
    final adding = o['pendingAddition'] as Map?;
    final bill = o['bill'] as Map;
    if (seg.length == 3) {
      return {
        'keyId': 'rzp_test', 'razorpayOrderId': 'order_${seg[2]}', 'currency': 'INR', 'orderNumber': o['number'],
        'amountPaise': adding?['amountPaise'] ?? bill['totalPaise'],
      };
    }
    if (adding == null) {
      ((o['payments'] as List).first as Map)['status'] = 'paid';
    } else {
      (o['items'] as List).addAll(_pendingLines.remove(o['id'])!);
      bill['subtotalPaise'] = (bill['subtotalPaise'] as int) + (adding['amountPaise'] as int);
      bill['totalPaise'] = (bill['totalPaise'] as int) + (adding['amountPaise'] as int);
      o['pendingAddition'] = null;
    }
    return {'status': 'paid'};
  }

  final Map<Object?, List<Map<String, dynamic>>> _pendingLines = {};

  void _checkMethod(Map<String, dynamic> body) {
    if (!(config['paymentMethods'] as List).contains(body['paymentMethod'])) {
      throw _Err(400, 'payment_method_unavailable', 'Cash on Delivery is no longer available. Please pay online.');
    }
  }

  Object? _orders(String method, List<String> seg, Map<String, dynamic> body, Map<String, String> headers) {
    Map<String, dynamic> find(String id) => orders.firstWhere((o) => o['id'] == id, orElse: () => throw _Err(404, 'not_found', 'Order not found.'));
    String key() {
      final k = headers['idempotency-key'];
      if (k == null || k.length < 8) throw _Err(400, 'idempotency_key_required', 'Send an Idempotency-Key header.');
      return k;
    }

    if (method == 'GET' && seg.isEmpty) return orders;
    if (method == 'GET') return find(seg[0]);
    if (method == 'POST' && seg.isNotEmpty && seg[0] == 'quote') {
      final p = _price(body['items'] as List, body['couponCode'] as String?);
      return {'subtotalPaise': p.sub, 'deliveryFeePaise': p.fee, 'discountPaise': p.discount, 'totalPaise': p.sub + p.fee - p.discount, 'couponCode': p.coupon};
    }
    if (method == 'POST' && seg.isEmpty) {
      final k = key();
      if (_byIdempotencyKey[k] != null) return _byIdempotencyKey[k];
      _checkMethod(body);
      if (profile['phone'] == null) throw _Err(400, 'phone_required', 'Please add your mobile number before ordering.');
      if (profile['email'] == null || profile['emailVerified'] == false) throw _Err(400, 'email_required', 'Please verify your email before ordering.');
      final p = _price(body['items'] as List, body['couponCode'] as String?);
      final addr = addresses.firstWhere((a) => a['id'] == body['addressId'], orElse: () => throw _Err(400, 'address_invalid', 'Choose a delivery address.'));
      _area(addr['societyId']);
      final lines = [for (final i in (body['items'] as List).cast<Map>()) _line(i['variantId'] as String, i['quantity'] as int, false)];
      final o = _order(lines, p.sub, p.fee, p.discount, p.coupon, DateTime.now(), 'placed', addr);
      ((o['payments'] as List).first as Map)['status'] = 'pending'; // until it is paid through Razorpay
      orders.insert(0, o);
      notifications.insert(0, {
        'id': _id(), 'event': 'order_placed', 'title': 'Order ${o['number']} placed', 'body': 'We have received your order.',
        'orderId': o['id'], 'read': false, 'createdAt': DateTime.now().toUtc().toIso8601String(), 'sentOnWhatsapp': prefs['whatsappOptIn'],
      });
      return _byIdempotencyKey[k] = o;
    }
    if (method == 'POST' && seg.length == 2 && seg[1] == 'additions') {
      final k = key();
      if (_byIdempotencyKey[k] != null) return _byIdempotencyKey[k];
      final o = find(seg[0]);
      if (o['canAddItems'] != true) throw _Err(409, 'add_items_closed', 'The window to add items has ended.');
      _checkMethod(body);
      final p = _price(body['items'] as List, null, adding: true);
      _pendingLines[o['id']] = [for (final i in (body['items'] as List).cast<Map>()) _line(i['variantId'] as String, i['quantity'] as int, true)];
      o['pendingAddition'] = {'id': _id(), 'amountPaise': p.sub};
      return _byIdempotencyKey[k] = o;
    }
    throw _Err(404, 'not_found', 'Not found.');
  }
}

class _Err implements Exception {
  _Err(this.status, this.code, this.message);
  final int status;
  final String code, message;
}
