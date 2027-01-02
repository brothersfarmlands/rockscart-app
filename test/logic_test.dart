import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rockscart/api.dart';
import 'package:rockscart/catalogue.dart';
import 'package:rockscart/chatbot.dart';
import 'package:rockscart/models.dart';
import 'package:rockscart/pricing.dart';
import 'package:rockscart/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

Order _order({required DateTime date, OrderStatus status = OrderStatus.placed, DateTime? until}) => Order(
      id: 'o1', number: '101', date: date, items: const [OrderItem(productId: 'tomato', variantIndex: 0, qty: 1, price: 4500)],
      subtotal: 4500, delivery: 2500, discount: 0, total: 7000, status: status, address: 'Home', payment: 'UPI',
      addItemsUntil: until,
    );

/// A signed-in store on a fresh fake backend.
Future<(Store, FakeBackend)> _signedIn({bool withAddress = true}) async {
  final backend = FakeBackend()..signedIn = true;
  if (withAddress) backend.addAddress();
  final store = backend.store();
  expect(await store.restoreSession(), isTrue);
  return (store, backend);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadCatalogueFixtures);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('pricing (paise, rules from GET /config and /coupons)', () {
    test('delivery is ₹25 below ₹199 and free from ₹199', () {
      expect(deliveryFee(19800), 2500);
      expect(deliveryFee(19900), 0);
      expect(deliveryFee(0), 0);
    });

    test('coupons follow their minimum order and caps', () {
      expect(couponDiscount(findCoupon('fresh50'), 29800), 0);
      expect(couponDiscount(findCoupon('FRESH50'), 29900), 5000);
      expect(couponDiscount(findCoupon('ROCKS10'), 20000), 2000);
      expect(couponDiscount(findCoupon('ROCKS10'), 200000), 7500);
      expect(couponDiscount(findCoupon('FIRST100'), 49900), 10000);
      expect(findCoupon('FIRST100')!.firstOrderOnly, isTrue);
      expect(findCoupon('NOPE'), isNull);
    });

    test('bill totals', () {
      final bill = computeBill(const [BillLine(price: 4000, mrp: 5000, qty: 2)]);
      expect(bill.subtotal, 8000);
      expect(bill.productSavings, 2000);
      expect(bill.delivery, 2500);
      expect(bill.total, 10500);
      expect(computeBill(const [BillLine(price: 4000, mrp: 5000, qty: 2)], adding: true).total, 8000);
    });

    test('handling fee and other charges are added once per order, never on added items', () {
      final before = shopConfig;
      addTearDown(() => shopConfig = before);
      shopConfig = ShopConfig.fromJson({
        ...(fixture('config') as Map).cast<String, dynamic>(),
        'handlingFeePaise': 500,
        'extraCharges': [{'name': 'Rain charge', 'amountPaise': 1000}],
      });
      const lines = [BillLine(price: 4000, mrp: 5000, qty: 2)];
      expect(computeBill(lines).charges.map((c) => c.name), ['Handling fee', 'Rain charge']);
      expect(computeBill(lines).total, 8000 + 2500 + 1500);
      expect(computeBill(lines, adding: true).total, 8000);
      expect(computeBill(const []).total, 0);
    });

    test('cash is never offered, even when an old server lists it', () {
      expect(ShopConfig.fromJson({'paymentMethods': ['cod']}).paymentMethods, isEmpty);
      expect(ShopConfig.fromJson({'paymentMethods': ['cod', 'upi']}).paymentMethods, ['upi']);
    });

    test('items can be added for 30 minutes after ordering, or until the server says', () {
      final placed = DateTime(2026, 1, 1, 10);
      expect(canAddItems(_order(date: placed), placed.add(const Duration(minutes: 29))), isTrue);
      expect(canAddItems(_order(date: placed), placed.add(const Duration(minutes: 30))), isFalse);
      expect(canAddItems(_order(date: placed, status: OrderStatus.delivered), placed.add(const Duration(minutes: 5))), isFalse);
      expect(canAddItems(_order(date: placed, status: OrderStatus.cancelled), placed.add(const Duration(minutes: 5))), isFalse);
      final until = placed.add(const Duration(minutes: 10));
      expect(canAddItems(_order(date: placed, until: until), placed.add(const Duration(minutes: 11))), isFalse);
    });

    test('rupee format uses Indian grouping and shows paise only when needed', () {
      expect(formatINR(12500000), '₹1,25,000');
      expect(formatINR(3800), '₹38');
      expect(formatINR(1250), '₹12.50');
    });
  });

  group('catalogue (built from API responses)', () {
    test('four categories with products', () {
      expect(Catalogue.categories.map((c) => c.slug), ['vegetables', 'fruits', 'pulses', 'rice']);
      for (final c in Catalogue.categories) {
        expect(Catalogue.byCategory(c.slug), isNotEmpty);
      }
    });

    test('products keep the slug as id, the server id, and variant ids in paise', () {
      final t = Catalogue.product('tomato')!;
      expect(t.uuid, isNotEmpty);
      expect(Catalogue.productByUuid(t.uuid), same(t));
      expect(t.variants.map((v) => v.price), [1100, 2000, 3800]);
      expect(t.variants.every((v) => v.id.isNotEmpty), isTrue);
      expect(Catalogue.variantIndex('tomato', t.variants[2].id), 2);
      expect(Catalogue.variantIndex('tomato', 'nope'), -1);
    });

    test('every product sits in exactly one sub-category of its own category', () {
      for (final p in Catalogue.products) {
        final homes = Catalogue.subcategories.where((s) => s.productIds.contains(p.id)).toList();
        expect(homes.length, 1, reason: p.id);
        expect(homes.single.category, p.category, reason: p.id);
      }
    });

    test('search works in English and Hindi', () {
      expect(Catalogue.search('tomato').take(2).map((p) => p.id), containsAll(['tomato', 'hybridtomato']));
      expect(Catalogue.search('pyaz').map((p) => p.id), contains('onion'));
      expect(Catalogue.search('TAMATAR').map((p) => p.id), contains('tomato'));
      expect(Catalogue.search('zzzz'), isEmpty);
      expect(Catalogue.search('  '), isEmpty);
    });

    test('other types of the same item', () {
      final v = Catalogue.varieties('tomato');
      expect(v.name, 'Tomato');
      expect(v.products.map((p) => p.id), ['hybridtomato']);
      expect(Catalogue.varieties('banana').products, isEmpty);
    });

    test('media URLs on localhost point at the API host', () {
      final api = Api(baseUrl: 'http://10.0.2.2:4000', tokens: MemoryTokenStore());
      expect(api.media('http://localhost:4000/media/a.webp'), 'http://10.0.2.2:4000/media/a.webp');
      expect(api.media('https://cdn.example.com/a.webp'), 'https://cdn.example.com/a.webp');
      expect(api.media(null), '');
    });
  });

  group('chat assistant', () {
    test('asks the server and maps its links to screens', () async {
      final (store, _) = await _signedIn();
      final r = await askBot(store.api, 'Delivery charges', orders: const []);
      expect(r.text, contains('₹199'));
      expect(r.links.single.route, '/deals');
    });

    test('answers on its own when the server is unreachable', () async {
      final backend = FakeBackend()..offline = true;
      final r = await askBot(backend.store().api, 'Delivery charges', orders: const []);
      expect(r.text, allOf(contains('₹199'), contains('₹25')));
    });

    test('offline answers: orders, coupons, products and fallback', () {
      final active = _order(date: DateTime.now(), status: OrderStatus.outForDelivery);
      final r = botReply('Where is my order?', orders: [active]);
      expect(r.text, contains('101'));
      expect(r.links.first.route, '/track/o1');
      expect(botReply('track my order', orders: const []).text, contains('no orders yet'));
      expect(botReply('Offers & coupons', orders: const []).text, allOf(contains('FRESH50'), contains('ROCKS10'), contains('FIRST100')));
      expect(botReply('do you have tomato', orders: const []).products.map((p) => p.id), contains('tomato'));
      expect(botReply('pyaz ka price', orders: const []).products.map((p) => p.id), contains('onion'));
      expect(botReply('xyzzy qwerty', orders: const []).links.single.route, '/help');
    });
  });

  group('store', () {
    test('sign in with an OTP loads the account', () async {
      final backend = FakeBackend()..addAddress();
      final store = backend.store();
      expect(await store.restoreSession(), isFalse);
      expect(await store.requestOtp('98765 43210'), '1234');
      await expectLater(store.verifyOtp('9876543210', '0000'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'otp_invalid')));
      await store.verifyOtp('9876543210', '1234', whatsappOptIn: true);
      expect(store.user?.phone, '98765 43210');
      expect(store.user?.name, 'Asha Verma');
      expect(store.addresses, hasLength(1));
      expect(store.pref('whatsapp'), isTrue);
    });

    test('cart, coupon and a normal order are priced by the server', () async {
      final (s, backend) = await _signedIn();
      s.setQty('tomato', 2, 2); // 2 × ₹38
      expect(s.bill.subtotal, 7600);
      expect(s.bill.delivery, 2500);
      s.setQty('mango', 0, 1); // + ₹249
      expect(await s.checkCoupon('FRESH50'), isNull);
      s.applyCoupon('FRESH50');
      expect(s.bill.subtotal, 32500);
      expect(s.bill.delivery, 0);
      expect(s.bill.discount, 5000);
      final id = await s.placeOrder('upi');
      final o = s.order(id)!;
      expect(o.total, 27500);
      expect(o.number, '101');
      expect(s.needsPayment(id), isTrue);
      await s.payOnline(id);
      expect(s.needsPayment(id), isFalse);
      expect(o.items.first.name, isNotEmpty);
      expect(backend.orders.single['bill']['couponCode'], 'FRESH50');
      expect(s.cart, isEmpty);
      expect(s.couponCode, isNull);
    });

    test('signing in again without the WhatsApp tick keeps an earlier yes', () async {
      final backend = FakeBackend()..prefs['whatsappOptIn'] = true;
      final store = backend.store();
      await store.verifyOtp('9876543210', '1234');
      expect(store.pref('whatsapp'), isTrue);
    });

    test('trying again after a lost reply does not place the order twice', () async {
      final (s, backend) = await _signedIn();
      s.setQty('tomato', 0, 1);
      backend.loseNextReply = true;
      await expectLater(s.placeOrder('upi'), throwsA(isA<ApiException>().having((e) => e.isNetwork, 'isNetwork', isTrue)));
      expect(backend.orders, hasLength(1));
      final id = await s.placeOrder('upi');
      expect(backend.orders, hasLength(1));
      expect(backend.orders.single['id'], id);
      // The same basket bought again later is a new order.
      s.setQty('tomato', 0, 1);
      expect(await s.placeOrder('upi'), isNot(id));
      expect(backend.orders, hasLength(2));
    });

    test('a server restart does not sign the customer out', () async {
      final backend = FakeBackend()..signedIn = true;
      final s = backend.store();
      backend.restarting = true;
      await expectLater(s.restoreSession(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 503)));
      expect(s.api.hasSession, isTrue);
      backend.restarting = false;
      expect(await s.restoreSession(), isTrue);
    });

    test('a refused session signs the customer out', () async {
      final backend = FakeBackend()..signedIn = true;
      final s = backend.store();
      backend.signedIn = false;
      expect(await s.restoreSession(), isFalse);
      expect(s.api.hasSession, isFalse);
    });

    test('first-order coupons are refused once there is an order', () async {
      final (s, backend) = await _signedIn();
      backend.addOrder(status: 'delivered', placedAt: DateTime.now().subtract(const Duration(days: 3)));
      s.setQty('everydaybasmati', 1, 1); // ₹425
      s.setQty('mango', 0, 1);
      expect(await s.checkCoupon('FIRST100'), contains('first order'));
    });

    test('adding items to a fresh order: no delivery fee, no coupon, same order', () async {
      final (s, _) = await _signedIn();
      s.setQty('tomato', 0, 1);
      final id = await s.placeOrder('upi');
      await s.payOnline(id);
      final first = s.order(id)!;
      s.startAddItems(id);
      s.setQty('onion', 0, 1);
      expect(s.addOnOrder?.id, id);
      expect(s.bill.delivery, 0);
      final add = s.bill.total;
      final count = s.orders.length;
      expect(await s.placeOrder('upi'), id);
      expect(s.orders.length, count);
      // The added items join the order only once they are paid.
      expect(s.order(id)!.total, first.total);
      expect(s.order(id)!.pendingAddition, add);
      await s.payOnline(id);
      expect(s.order(id)!.pendingAddition, isNull);
      expect(s.order(id)!.total, first.total + add);
      expect(s.order(id)!.items.length, 2);
      expect(s.order(id)!.items.last.addedLater, isTrue);
      expect(s.addToOrderId, isNull);
    });

    test('the delivery area is asked once and kept on the account', () async {
      final (s, backend) = await _signedIn(withAddress: false);
      expect(s.needsArea, isTrue);
      await s.requestArea(const AreaRequest(sector: 'Sector 19', society: 'House 12', city: 'Faridabad'));
      expect((s.needsArea, s.outsideArea), (false, true));
      await s.loadAreas();
      expect(findArea(s.areas, FakeBackend.societyId)!.sector.name, 'Sector 88');
      await s.chooseArea(FakeBackend.societyId);
      expect((s.needsArea, s.outsideArea), (false, false));
      expect(backend.prefs['societyId'], FakeBackend.societyId);
      final again = backend.store();
      await again.restoreSession();
      expect(again.needsArea, isFalse);
    });

    test('a refund lists every deduction', () async {
      final (s, backend) = await _signedIn();
      final o = backend.addOrder(status: 'cancelled', placedAt: DateTime.now());
      o['refund'] = {
        'paidPaise': 14900, 'amountPaise': 12300, 'status': 'sent',
        'deductions': [{'name': 'Travelling charges', 'amountPaise': 2000}, {'name': 'Managing charges', 'amountPaise': 600}],
      };
      await s.loadOrders();
      final r = s.order(o['id'] as String)!.refund!;
      expect((r.paid, r.amount, r.sent), (14900, 12300, true));
      expect(r.deductions.map((d) => d.amount), [2000, 600]);
    });

    test('old orders cannot take added items', () async {
      final (s, backend) = await _signedIn();
      final old = backend.addOrder(status: 'delivered', placedAt: DateTime.now().subtract(const Duration(days: 2)));
      await s.loadOrders();
      s.startAddItems(old['id'] as String);
      s.setQty('tomato', 0, 1);
      expect(s.addOnOrder, isNull);
      expect(s.bill.delivery, 2500);
    });

    test('the cart is limited by stock', () async {
      final (s, _) = await _signedIn();
      final limit = s.maxQty('tomato', 0);
      expect(limit, greaterThan(0));
      s.setQty('tomato', 0, limit + 5);
      expect(s.getQty('tomato', 0), limit);
    });

    test('all pack sizes of a product share its stock', () async {
      addTearDown(loadCatalogueFixtures);
      final (s, _) = await _signedIn();
      final said = <String>[];
      s.onError = said.add;
      stockLeft('tomato', 1000); // 250 g, 500 g and 1 kg packs
      expect([for (var i = 0; i < 3; i++) s.maxQty('tomato', i)], [4, 2, 1]);
      s.setQty('tomato', 1, 1);
      expect([for (var i = 0; i < 3; i++) s.maxQty('tomato', i)], [2, 2, 0]);
      s.addToCart('tomato', 2);
      expect(s.getQty('tomato', 2), 0);
      s.setQty('tomato', 0, 8);
      expect(s.getQty('tomato', 0), 2);
      s.addToCart('tomato', 0);
      expect(s.getQty('tomato', 0), 2);
      expect(said, List.filled(3, 'Out of stock. No more ${Catalogue.product('tomato')!.name} left'));
    });

    test('a cart that is over the stock is brought back when the stock is read again', () async {
      final (s, _) = await _signedIn();
      s.setQty('tomato', 0, 40);
      final said = <String>[];
      s.onError = said.add;
      final items = Catalogue.products;
      final p = Catalogue.product('tomato')!;
      expect(items, isNotEmpty);
      s.cart = [CartItem(productId: 'tomato', variantIndex: 0, qty: p.variants[0].maxQuantity + 5, variantId: p.variants[0].id)];
      await s.reloadCatalogue();
      expect(s.getQty('tomato', 0), s.maxQty('tomato', 0));
      expect(said.single, contains(p.name));
    });

    test('wishlist, preferences and theme are saved on the server', () async {
      final (s, backend) = await _signedIn();
      await s.toggleWishlist('tomato');
      expect(backend.wishlist, [Catalogue.product('tomato')!.uuid]);
      await s.setPref('promotions', false);
      expect(backend.prefs['promotions'], isFalse);
      s.setTheme(ThemeMode.dark);
      await Future<void>.delayed(Duration.zero);
      expect(backend.prefs['theme'], 'dark');
      await s.toggleWishlist('tomato');
      expect(backend.wishlist, isEmpty);
    });

    test('cart and theme survive a restart; the session comes back', () async {
      final backend = FakeBackend()..signedIn = true;
      final s = backend.store();
      await s.restoreSession();
      s.setQty('tomato', 1, 2);
      s.setTheme(ThemeMode.dark);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final again = backend.store();
      await again.hydrate();
      expect(again.themeMode, ThemeMode.dark);
      expect(again.getQty('tomato', 1), 2);
      expect(await again.restoreSession(), isTrue);
    });

    test('addresses keep exactly one default', () async {
      final (s, _) = await _signedIn();
      final saved = await s.saveAddress(const Address(
          id: '', label: 'Other', name: 'A', mobile: '98765 43210', house: '1', street: 'S', landmark: '', city: 'C', state: 'D', pincode: '', isDefault: true, societyId: FakeBackend.societyId));
      expect((saved.street, saved.pincode, saved.canDeliver), ('Green Heights, Sector 88', '', true));
      expect(s.addresses.where((a) => a.isDefault).single.id, saved.id);
      expect(await s.deleteAddress(saved.id), isTrue);
      expect(s.addresses.single.isDefault, isTrue);
    });

    test('logout clears the account but keeps nothing of it on the phone', () async {
      final (s, backend) = await _signedIn();
      await s.logout();
      expect(s.user, isNull);
      expect(s.addresses, isEmpty);
      expect(backend.signedIn, isFalse);
      expect(s.api.hasSession, isFalse);
    });
  });

  group('online payment state', () {
    Map<String, dynamic> order(String status, List<Map<String, dynamic>> payments) =>
        {'id': 'o1', 'number': '101', 'status': status, 'placedAt': '2026-12-13T09:00:00Z', 'items': [], 'bill': {'totalPaise': 4700}, 'payments': payments};
    test('UPI order waits for payment until it is paid', () {
      expect(Order.fromJson(order('placed', [{'method': 'upi', 'status': 'pending', 'forAddedItems': false}])).awaitingOnlinePayment, isTrue);
      expect(Order.fromJson(order('placed', [{'method': 'upi', 'status': 'paid', 'forAddedItems': false}])).awaitingOnlinePayment, isFalse);
    });
    test('cash and cancelled orders never ask for online payment', () {
      expect(Order.fromJson(order('placed', [{'method': 'cod', 'status': 'pending', 'forAddedItems': false}])).awaitingOnlinePayment, isFalse);
      expect(Order.fromJson(order('cancelled', [{'method': 'card', 'status': 'pending', 'forAddedItems': false}])).awaitingOnlinePayment, isFalse);
    });
  });

  group('profile completion', () {
    test('a Google account without a mobile number is 40% complete and needs a phone', () {
      final g = AppUser.fromJson({'id': 'a', 'name': 'Asha', 'email': 'asha@example.com', 'phone': null});
      expect(g.needsPhone, isTrue);
      expect(g.completionPercent, 40);
      final done = g.copyWith(phone: '98111 44455');
      expect(done.needsPhone, isFalse);
      expect(done.completionPercent, 100);
    });
    test('a mobile number alone is 60%; an email counts only once it is verified', () {
      final j = {'id': 'a', 'name': '', 'email': null, 'emailVerified': false, 'phone': '+919811144455'};
      expect(AppUser.fromJson(j).completionPercent, 60);
      final typed = AppUser.fromJson({...j, 'email': 'asha@example.com'});
      expect(typed.needsEmail, isTrue);
      expect(typed.completionPercent, 60);
      expect(AppUser.fromJson({...j, 'email': 'asha@example.com', 'emailVerified': true}).completionPercent, 90);
    });
  });
}
