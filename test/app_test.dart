import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rockscart/app.dart';
import 'package:rockscart/catalogue.dart';
import 'package:rockscart/store.dart';
import 'package:rockscart/widgets/product_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

Future<void> _loadFonts() async {
  for (final (family, files) in [
    ('Montserrat', ['Montserrat-Regular', 'Montserrat-SemiBold', 'Montserrat-Bold', 'Montserrat-ExtraBold']),
    ('NunitoSans', ['NunitoSans-Regular', 'NunitoSans-SemiBold', 'NunitoSans-Bold', 'NunitoSans-ExtraBold']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
    }
    await loader.load();
  }
}

/// A phone-sized screen (390 × 844 points).
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// A signed-in customer with one saved address, an order on its way and a delivered one.
class _World {
  _World() {
    backend.addAddress();
    delivered = backend.addOrder(status: 'delivered', placedAt: DateTime.now().subtract(const Duration(days: 4)), items: {'toordal': 1, 'banana': 2})['id'] as String;
    active = backend.addOrder(status: 'out_for_delivery', placedAt: DateTime.now().subtract(const Duration(minutes: 40)), items: {'tomato': 1, 'onion': 1, 'mango': 1}, riderName: 'Imran Khan')['id'] as String;
    backend.notifications.addAll([
      {'id': 'n1', 'event': 'out_for_delivery', 'title': 'Your order is on the way', 'body': 'Imran Khan is on the way with your order.', 'orderId': active, 'read': false, 'createdAt': DateTime.now().toUtc().toIso8601String(), 'sentOnWhatsapp': true},
      {'id': 'n2', 'event': 'delivered', 'title': 'Order delivered', 'body': 'Delivered to your doorstep.', 'orderId': delivered, 'read': true, 'createdAt': DateTime.now().subtract(const Duration(days: 4)).toUtc().toIso8601String(), 'sentOnWhatsapp': false},
    ]);
  }
  final FakeBackend backend = FakeBackend()..signedIn = true;
  late final String active, delivered;
}

Future<Store> _open(WidgetTester tester, String route, {bool dark = false, bool signedIn = true, _World? world, void Function(Store)? prepare}) async {
  _phone(tester);
  final w = world ?? _World();
  w.backend.signedIn = signedIn;
  final store = w.backend.store();
  if (signedIn) await tester.runAsync(store.restoreSession);
  if (dark) store.themeMode = ThemeMode.dark;
  prepare?.call(store);
  await tester.pumpWidget(RocksCartApp(key: UniqueKey(), store: store, initialRoute: route));
  await tester.pump(const Duration(milliseconds: 300));
  return store;
}

/// Lets network replies from the fake backend arrive (they are real futures, outside fake time).
Future<void> _net(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Lets screen transitions finish without waiting for endless timers (banner slider, countdowns).
Future<void> _settle(WidgetTester tester) async {
  await _net(tester);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFonts();
    loadCatalogueFixtures();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const routes = [
    '/login', '/otp?phone=9876543210', '/otp?phone=9876543210&dev=123456', '/home', '/categories', '/category/vegetables',
    '/category/fruits?sub=citrus', '/category/pulses', '/category/rice', '/product/tomato', '/product/mustardoil', '/search',
    '/search?q=dal', '/search?q=zzzz', '/cart', '/checkout', '/area', '/order-success/ACTIVE', '/track/ACTIVE', '/track/DELIVERED',
    '/track/NOPE', '/orders', '/deals', '/profile', '/wishlist', '/addresses', '/payments', '/notifications', '/alerts', '/privacy',
    '/about', '/share', '/help', '/chat', '/nowhere',
  ];

  for (final dark in [false, true]) {
    for (final route in routes) {
      testWidgets('$route lays out on a phone without overflow (${dark ? 'dark' : 'light'})', (tester) async {
        final w = _World();
        await _open(tester, route.replaceAll('ACTIVE', w.active).replaceAll('DELIVERED', w.delivered), dark: dark, world: w, prepare: (s) {
          s.setQty('tomato', 1, 2);
          s.setQty('everydaybasmati', 0, 1);
        });
        await _settle(tester);
        expect(tester.takeException(), isNull);
        await _close(tester);
      });
    }
  }

  testWidgets('a narrow phone (320 wide) with large text still fits the main screens', (tester) async {
    for (final route in ['/home', '/category/vegetables', '/product/tomato', '/cart', '/checkout', '/profile', '/alerts', '/orders']) {
      tester.view.physicalSize = const Size(320 * 2, 640 * 2);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final store = _World().backend.store();
      await tester.runAsync(store.restoreSession);
      store.setQty('tomato', 1, 2);
      await tester.pumpWidget(RocksCartApp(key: UniqueKey(), store: store, initialRoute: route));
      await _settle(tester);
      final error = tester.takeException();
      expect(error, isNull, reason: '$route\n${error is FlutterError ? error.toStringDeep() : error}');
      await _close(tester);
    }
  });

  testWidgets('splash goes to login for a new user', (tester) async {
    await _open(tester, '/', signedIn: false);
    await tester.pump(const Duration(milliseconds: 1300));
    await _settle(tester);
    expect(find.text('Login or Sign up'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('splash signs a returning customer straight in', (tester) async {
    final w = _World();
    _phone(tester);
    final store = w.backend.store();
    await tester.pumpWidget(RocksCartApp(key: UniqueKey(), store: store, initialRoute: '/'));
    await tester.pump(const Duration(milliseconds: 1300));
    await _settle(tester);
    expect(store.user?.name, 'Asha Verma');
    expect(find.text('Delivery in 15 mins'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('splash offers a retry when the API is unreachable', (tester) async {
    final w = _World()..backend.offline = true;
    _phone(tester);
    await tester.pumpWidget(RocksCartApp(key: UniqueKey(), store: w.backend.store(), initialRoute: '/'));
    await tester.pump(const Duration(milliseconds: 1300));
    await _settle(tester);
    expect(find.text('Try again'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('splash opens the shop by itself once the server is awake', (tester) async {
    final w = _World()..backend.restarting = true;
    w.backend.signedIn = true;
    _phone(tester);
    await tester.pumpWidget(RocksCartApp(key: UniqueKey(), store: w.backend.store(), initialRoute: '/'));
    await tester.pump(const Duration(milliseconds: 1300));
    await _settle(tester);
    expect(find.text('Try again'), findsOneWidget);
    w.backend.restarting = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 1300));
    await _settle(tester);
    expect(find.text('Try again'), findsNothing);
    expect(w.backend.calls, contains('GET /me'));
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('login → OTP → home', (tester) async {
    final w = _World();
    final store = await _open(tester, '/login', signedIn: false, world: w);
    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await _settle(tester);
    expect(find.text('Verify your number'), findsOneWidget);
    expect(find.textContaining('your code is 1234'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1234');
    await _settle(tester);
    await _settle(tester);
    expect(store.user?.phone, '98765 43210');
    expect(store.orders, hasLength(2));
    expect(find.text('Delivery in 15 mins'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a wrong OTP is explained and can be retried', (tester) async {
    await _open(tester, '/otp?phone=9876543210&dev=1234', signedIn: false);
    await tester.enterText(find.byType(TextField), '0000');
    await _settle(tester);
    expect(find.text('That code is incorrect or has expired.'), findsOneWidget);
    expect(find.text('Verify your number'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('WhatsApp choice on login is sent when signing in', (tester) async {
    final w = _World();
    final store = await _open(tester, '/login', signedIn: false, world: w);
    expect(store.pref('whatsapp'), isFalse);
    await tester.tap(find.text('Receive order updates and offers on WhatsApp'));
    await tester.pump();
    expect(store.pref('whatsapp'), isTrue);
    await tester.runAsync(() => store.verifyOtp('9876543210', '1234', whatsappOptIn: store.pref('whatsapp')));
    expect(w.backend.prefs['whatsappOptIn'], isTrue);
    await _close(tester);
  });

  testWidgets('add to cart, place an order, then add a forgotten item at no extra fee', (tester) async {
    final w = _World();
    final store = await _open(tester, '/product/tomato', world: w);
    await _settle(tester);
    await tester.tap(find.textContaining('Add · ₹'));
    await tester.pump();
    expect(store.cart.single.productId, 'tomato');

    Navigator.of(tester.element(find.byType(Scaffold).first)).pushNamed('/cart');
    await _settle(tester);
    expect(find.textContaining('more for FREE delivery'), findsOneWidget);
    await tester.tap(find.text('Proceed to Checkout'));
    await _settle(tester);
    expect(find.text('Delivery address'), findsOneWidget);
    final total = store.bill.total;
    expect(store.bill.delivery, 2500);
    await tester.tap(find.text('Pay and Order'));
    await _settle(tester);
    await _settle(tester);
    expect(find.text('Order placed!'), findsOneWidget);
    final order = store.orders.first;
    expect(order.total, total);
    expect(w.backend.orders.first['id'], order.id);

    await tester.scrollUntilVisible(find.text('Forgot to add something?'), 200);
    expect(find.text('Add items now at no extra fee.'), findsOneWidget);
    expect(find.textContaining('left of 30 minutes'), findsOneWidget);
    await tester.ensureVisible(find.text('Add items'));
    await tester.pump();
    await tester.tap(find.text('Add items'));
    await _settle(tester);
    expect(store.addToOrderId, order.id);
    expect(find.text('Delivery in 15 mins'), findsOneWidget);

    store.setQty('onion', 0, 1);
    await tester.pump();
    expect(find.textContaining('Adding to order #${order.number}'), findsOneWidget);
    expect(store.bill.delivery, 0);
    final extra = store.bill.total;
    Navigator.of(tester.element(find.byType(Scaffold).first)).pushNamed('/checkout');
    await _settle(tester);
    expect(find.text('Delivery address'), findsNothing);
    await tester.tap(find.text('Pay and Add'));
    await _settle(tester);
    await _settle(tester);
    expect(store.orders.first.id, order.id);
    expect(store.orders.first.total, total + extra);
    await _close(tester);
  });

  testWidgets('an order needs a society; an old address is completed first', (tester) async {
    final w = _World();
    w.backend.addresses.clear();
    w.backend.addAddress(old: true);
    final store = await _open(tester, '/checkout', world: w, prepare: (s) => s.setQty('tomato', 1, 2));
    await _settle(tester);
    expect(find.text('Choose your sector and society to deliver here'), findsOneWidget);
    final before = store.orders.length;

    await tester.tap(find.text('Pay and Order'));
    await _settle(tester);
    expect(find.text('Choose your sector'), findsOneWidget);
    await tester.tap(find.text('Choose your sector'));
    await _settle(tester);
    await tester.tap(find.text('Sector 88'));
    await _settle(tester);
    await tester.tap(find.text('Choose your society'));
    await _settle(tester);
    await tester.tap(find.text('Green Heights'));
    await _settle(tester);
    await tester.ensureVisible(find.text('Save address'));
    await tester.pump();
    await tester.tap(find.text('Save address'));
    await _settle(tester);
    expect(store.selectedAddress?.canDeliver, isTrue);
    expect(store.selectedAddress?.street, 'Green Heights, Sector 88');
    expect(store.orders.length, before);

    await tester.tap(find.text('Pay and Order'));
    await _settle(tester);
    await _settle(tester);
    expect(find.text('Order placed!'), findsOneWidget);
    expect(store.needsPayment(store.orders.first.id), isFalse);
    await _close(tester);
  });

  testWidgets('the email pop-up comes back each time the app opens, until the email is verified', (tester) async {
    final w = _World()..backend.profile.addAll({'email': null, 'emailVerified': false});
    var store = await _open(tester, '/home', world: w);
    await _settle(tester);
    expect(find.text('Add your email'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await _settle(tester);
    expect(find.text('Add your email'), findsNothing);
    expect(find.text('Your profile is 70% complete'), findsOneWidget);
    expect(find.text('70%'), findsNWidgets(2)); // the card and the Profile icon
    // Moving around in the shop does not bring it back; opening the app again does.
    Navigator.of(tester.element(find.byType(Scaffold).first)).pushNamedAndRemoveUntil('/home', (_) => false);
    await _settle(tester);
    expect(find.text('Add your email'), findsNothing);
    await _close(tester);

    store = await _open(tester, '/home', world: w);
    await _settle(tester);
    expect(find.text('Add your email'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'asha@example.com');
    await tester.pump();
    await tester.tap(find.text('Send code'));
    await _settle(tester);
    expect(find.textContaining('Your code is 4826'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1111');
    await tester.pump();
    await tester.tap(find.text('Verify email'));
    await _settle(tester);
    expect(find.text('That code is incorrect or has expired.'), findsOneWidget);
    expect(store.user!.needsEmail, isTrue);
    await tester.enterText(find.byType(TextField), '4826');
    await tester.pump();
    await tester.tap(find.text('Verify email'));
    await _settle(tester);
    expect(store.user!.email, 'asha@example.com');
    expect(find.text('Add your email'), findsNothing);
    expect(find.textContaining('% complete'), findsNothing);
    await _close(tester);

    await _open(tester, '/home', world: w);
    await _settle(tester);
    expect(find.text('Add your email'), findsNothing);
    await _close(tester);
  });

  testWidgets('reloading the website on an inner page signs back in first', (tester) async {
    final w = _World();
    _phone(tester);
    final store = w.backend.store();
    final loaded = Catalogue.products;
    Catalogue.products = [];
    addTearDown(() => Catalogue.products = loaded);
    await tester.pumpWidget(RocksCartApp(key: UniqueKey(), store: store, initialRoute: '/track/${w.active}'));
    await tester.pump(const Duration(seconds: 2));
    await _settle(tester);
    await _settle(tester);
    expect(store.user?.name, 'Asha Verma');
    expect(find.textContaining('Imran Khan'), findsWidgets);
    await _close(tester);
  });

  testWidgets('ordering without a verified email leads to the profile page, then back to checkout', (tester) async {
    final w = _World()..backend.profile.addAll({'email': 'asha@example.com', 'emailVerified': false});
    w.backend.showEmailCode = false;
    final store = await _open(tester, '/checkout', world: w, prepare: (s) => s.setQty('tomato', 1, 2));
    await _settle(tester);
    final before = store.orders.length;
    await tester.tap(find.text('Pay and Order'));
    await _settle(tester);
    expect(find.text('Email is needed to order'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await _settle(tester);
    expect(find.text('Pay and Order'), findsOneWidget);
    await tester.tap(find.text('Pay and Order'));
    await _settle(tester);
    await tester.tap(find.text('Go to my profile'));
    await _settle(tester);
    expect(find.text('Your profile is 70% complete'), findsOneWidget);
    await tester.tap(find.text('Send code'));
    await _settle(tester);
    expect(find.textContaining('Your code is'), findsNothing); // real emails: the code is only in the inbox
    await tester.enterText(find.byType(TextField), '4826');
    await tester.pump();
    await tester.tap(find.text('Verify email'));
    await _settle(tester);
    expect(find.text('Delivery address'), findsOneWidget);
    expect(store.orders.length, before);
    await tester.tap(find.text('Pay and Order'));
    await _settle(tester);
    await _settle(tester);
    expect(find.text('Order placed!'), findsOneWidget);
    expect(store.orders.length, before + 1);
    await _close(tester);
  });

  testWidgets('a new customer picks sector and society, or looks around', (tester) async {
    final w = _World()..backend.profile['name'] = '';
    w.backend.addresses.clear();
    final store = await _open(tester, '/home', world: w);
    await _settle(tester);
    expect(find.text('Where should we deliver?'), findsOneWidget);
    await tester.tap(find.text('My sector or society is not on the list'));
    await _settle(tester);
    expect(find.text("We don't deliver in your area yet"), findsOneWidget);
    expect(find.text('Look around the shop'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Full name'), 'Meera Joshi');
    await tester.enterText(find.widgetWithText(TextField, 'Sector 19'), 'Sector 21');
    await tester.enterText(find.widgetWithText(TextField, 'House 12, near the market'), 'House 5');
    await tester.pump();
    await tester.tap(find.text('Send my location'));
    await _settle(tester);
    await _settle(tester);
    expect(w.backend.prefs['areaRequest'], {'sector': 'Sector 21', 'society': 'House 5', 'city': 'Faridabad'});
    expect(store.user?.name, 'Meera Joshi');
    expect(find.text('House 5, Sector 21, Faridabad'), findsOneWidget);
    await tester.tap(find.text('Look around the shop'));
    await _settle(tester);
    expect(store.outsideArea, isTrue);
    expect(find.text("We don't deliver here yet"), findsOneWidget);
    await tester.runAsync(() => store.chooseArea(FakeBackend.societyId));
    await _settle(tester);
    expect(find.textContaining('Green Heights, Sector 88', findRichText: true), findsOneWidget);
    await _close(tester);
  });

  testWidgets('with 1 kg left, + stops at four 250 g packs, turns grey and says out of stock', (tester) async {
    addTearDown(loadCatalogueFixtures);
    stockLeft('tomato', 1000);
    final store = await _open(tester, '/cart', prepare: (s) => s.setQty('tomato', 0, 3));
    await _settle(tester);
    final plus = find.bySemanticsLabel('Increase quantity').first;
    await tester.tap(plus);
    await tester.pump();
    expect(store.getQty('tomato', 0), 4);
    expect(find.textContaining('Out of stock'), findsNothing);
    final stepper = tester.widget<QuantityStepper>(find.byType(QuantityStepper).first);
    expect(stepper.value, stepper.max);
    await tester.tap(plus);
    await tester.pump();
    expect(store.getQty('tomato', 0), 4);
    expect(find.textContaining('Out of stock'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('closing the payment screen leaves the order unpaid with a way to pay', (tester) async {
    final w = _World()..backend.payNow = false;
    final store = await _open(tester, '/checkout', world: w, prepare: (s) => s.setQty('tomato', 1, 2));
    await _settle(tester);
    await tester.tap(find.text('Pay and Order'));
    await _settle(tester);
    await _settle(tester);
    final id = store.orders.first.id;
    expect(find.text('Order placed!'), findsNothing);
    expect(store.needsPayment(id), isTrue);
    expect(find.textContaining('close automatically after 30 minutes'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a cancelled order shows the refund; an active one says to contact support', (tester) async {
    final w = _World();
    final o = w.backend.addOrder(status: 'cancelled', placedAt: DateTime.now());
    o['refund'] = {'paidPaise': 14900, 'amountPaise': 12300, 'status': 'pending', 'deductions': [{'name': 'Travelling charges', 'amountPaise': 2600}]};
    await _open(tester, '/track/${o['id']}', world: w);
    await _settle(tester);
    await tester.scrollUntilVisible(find.text('Refund to you'), 200);
    expect(find.text('Travelling charges'), findsOneWidget);
    expect(find.text('₹123'), findsOneWidget);
    await _close(tester);
    await _open(tester, '/track/${w.active}', world: w);
    await _settle(tester);
    await tester.scrollUntilVisible(find.text('Contact support'), 200);
    expect(find.text('Cancel order'), findsNothing);
    await _close(tester);
  });

  testWidgets('category screen switches sub-category', (tester) async {
    await _open(tester, '/category/vegetables');
    await _settle(tester);
    await tester.tap(find.text('Leafy & Herbs'));
    await _settle(tester);
    expect(find.textContaining('Leafy & Herbs · '), findsOneWidget);
    await _close(tester);
  });

  testWidgets('notifications come from the server and open their own order', (tester) async {
    final w = _World();
    await _open(tester, '/alerts', world: w);
    await _settle(tester);
    expect(find.text('Also sent on WhatsApp'), findsOneWidget);
    await tester.tap(find.text('Order delivered'));
    await _settle(tester);
    final number = w.backend.orders.firstWhere((o) => o['id'] == w.delivered)['number'];
    expect(find.text('Order #$number'), findsOneWidget);
    expect(find.text('Items in this order'), findsOneWidget);
    expect(w.backend.notifications.every((n) => n['read'] == true), isTrue);
    await _close(tester);
  });

  testWidgets('tracking shows the real delivery partner', (tester) async {
    final w = _World();
    await _open(tester, '/track/${w.active}', world: w);
    await _settle(tester);
    expect(find.text('Imran Khan'), findsOneWidget);
    expect(find.text('On the way to you'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('chat answers a suggested question', (tester) async {
    await _open(tester, '/chat');
    await tester.tap(find.text('Delivery charges'));
    await _settle(tester);
    expect(find.textContaining('Delivery is free on orders above ₹199'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('bottom bar shows Home, Categories, My Deals, Orders, Profile and switches screens', (tester) async {
    await _open(tester, '/home');
    for (final label in ['Home', 'Categories', 'My Deals', 'Orders', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }
    await tester.tap(find.text('My Deals'));
    await _settle(tester);
    expect(find.text('Coupons & Offers'), findsOneWidget);
    expect(find.text('ADD'), findsNothing);
    await _close(tester);
  });

  testWidgets('appearance switch turns on dark mode and saves it to the account', (tester) async {
    final w = _World();
    final store = await _open(tester, '/profile', world: w);
    await tester.scrollUntilVisible(find.text('Dark'), 200);
    await tester.tap(find.text('Dark'));
    await _settle(tester);
    expect(store.themeMode, ThemeMode.dark);
    expect(Theme.of(tester.element(find.text('Appearance'))).brightness, Brightness.dark);
    expect(w.backend.prefs['theme'], 'dark');
    await _close(tester);
  });
}
