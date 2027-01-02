import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'catalogue.dart';
import 'google_auth.dart';
import 'push.dart';
import 'models.dart';
import 'payments.dart';
import 'pricing.dart';

/// Notification choices; keys match the switches on the Notification Preferences screen.
const Map<String, bool> _defaultPrefs = {
  'orders': true,
  'offers': true,
  'newProducts': true,
  'promotions': true,
  'whatsapp': false,
};

/// App switch name → API field of `/v1/me/preferences`.
const Map<String, String> _prefFields = {
  'orders': 'orderUpdates',
  'offers': 'offers',
  'newProducts': 'newProducts',
  'promotions': 'promotions',
  'whatsapp': 'whatsappOptIn',
};

/// All user state. The account, addresses, wishlist, preferences, orders and inbox live on
/// the server; the cart, theme and saved payment labels are kept on the phone.
/// The screens only talk to this class.
class Store extends ChangeNotifier {
  Store({Api? api}) : api = api ?? Api() {
    this.api.onSignedOut = () {
      if (user == null) return;
      _clearAccount();
      onSignedOut?.call();
    };
  }

  final Api api;
  static const _storageKey = 'rockscart:v2';
  final Random _random = Random();

  /// Shows a short message for a failed background save (set by the app to a toast).
  void Function(String message)? onError;

  /// Called when the server ends the session, so the app can return to the login screen.
  VoidCallback? onSignedOut;

  ThemeMode themeMode = ThemeMode.light;
  AppUser? user;
  List<CartItem> cart = [];

  /// Wishlisted product slugs, newest first.
  List<String> wishlist = [];
  String? couponCode;

  /// Order the cart is being added to, while its add-items window is open.
  String? addToOrderId;
  List<Address> addresses = [];

  /// Sectors and societies we deliver to; loaded when they are first needed.
  List<Sector> areas = [];

  /// The society the customer picked after signing in.
  String? societyId;

  /// The customer said their society is not on the list: they can look around but not order.
  bool areaNotListed = false;

  /// What they told us about where they live, so the shop can start delivering there.
  AreaRequest? areaRequest;
  String? selectedAddressId;
  List<Order> orders = [];
  List<PaymentMethod> payments = [];
  Map<String, bool> prefs = Map.of(_defaultPrefs);
  List<InboxItem> inbox = [];
  int unreadCount = 0;

  /// True while orders are being fetched for the first time.
  bool ordersLoading = false;

  // ---- Saving on the phone --------------------------------------------------

  /// Reads what is kept on the phone; old or corrupt data falls back to the defaults.
  Future<void> hydrate() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_storageKey);
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
          j[key] is List ? (j[key] as List).map((e) => f(e as Map<String, dynamic>)).toList() : <T>[];
      themeMode = j['theme'] == 'dark' ? ThemeMode.dark : ThemeMode.light;
      cart = list('cart', CartItem.fromJson);
      couponCode = j['couponCode'] as String?;
      addToOrderId = j['addToOrderId'] as String?;
      selectedAddressId = j['selectedAddressId'] as String?;
      payments = list('payments', PaymentMethod.fromJson);
      areaNotListed = j['areaNotListed'] == true;
    } catch (_) {
      // Ignore corrupt storage and keep the defaults.
    }
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'theme': themeMode == ThemeMode.dark ? 'dark' : 'light',
        'cart': cart.map((c) => c.toJson()).toList(),
        'couponCode': couponCode,
        'addToOrderId': addToOrderId,
        'selectedAddressId': selectedAddressId,
        'areaNotListed': areaNotListed,
        'payments': payments.map((p) => p.toJson()).toList(),
      };

  void _changed() {
    notifyListeners();
    SharedPreferences.getInstance().then((p) => p.setString(_storageKey, jsonEncode(toJson()))).catchError((_) => false);
  }

  String _uid(String prefix) => '$prefix${_random.nextInt(1 << 31).toRadixString(36)}';

  void _report(Object e) => onError?.call(e is ApiException ? e.message : 'Something went wrong. Please try again.');

  // ---- Sign-in ----------------------------------------------------------------

  /// Signs back in with the saved session. Returns false when there is none or it has ended.
  /// Throws [ApiException] when the server can't be reached.
  Future<bool> restoreSession() async {
    if (!await api.restoreSession()) return false;
    try {
      await refreshAccount();
      return user != null;
    } on ApiException catch (e) {
      if (!const {400, 401, 403}.contains(e.status)) rethrow;
      await api.clearSession();
      _clearAccount();
      return false;
    }
  }

  /// Sends the one-time code by SMS. In development the API also returns it, and so does this.
  Future<String?> requestOtp(String phone) async {
    final r = await api.post('/auth/otp/request', {'phone': localMobile(phone)}) as Map;
    return r['devCode'] as String?;
  }

  Future<void> verifyOtp(String phone, String code, {bool whatsappOptIn = false}) async {
    final r = await api.post('/auth/otp/verify', {
      'phone': localMobile(phone),
      'code': code,
      // Sent only when ticked, so signing in again never switches off a choice made earlier.
      if (whatsappOptIn) 'whatsappOptIn': true,
    });
    await api.setSession((r as Map).cast<String, dynamic>());
    user = AppUser.fromJson((r['profile'] as Map).cast<String, dynamic>());
    notifyListeners();
    await refreshAccount();
  }

  /// Signs in with a Firebase ID token (Google sign-in). Same session as the SMS code login.
  Future<void> firebaseSignIn(String idToken, {bool whatsappOptIn = false}) async {
    final r = await api.post('/auth/firebase', {'idToken': idToken, if (whatsappOptIn) 'whatsappOptIn': true});
    await api.setSession((r as Map).cast<String, dynamic>());
    user = AppUser.fromJson((r['profile'] as Map).cast<String, dynamic>());
    notifyListeners();
    await refreshAccount();
  }

  /// Adds a mobile number to the signed-in account with the SMS code from [requestOtp].
  Future<void> addPhone(String phone, String code) async {
    final r = await api.put('/me/phone', {'phone': localMobile(phone), 'code': code});
    user = AppUser.fromJson((r as Map).cast<String, dynamic>());
    notifyListeners();
  }

  /// The email waiting for its code, so closing the pop-up and opening the profile carries on where it was.
  /// [devCode] is the code itself, which the server tells us only while it cannot send emails yet.
  ({String email, String? devCode, DateTime at})? pendingEmail;

  /// Sends a code to an email the customer wants to use.
  Future<void> requestEmailCode(String email) async {
    final r = await api.post('/me/email/code', {'email': email.trim()}) as Map;
    pendingEmail = (email: email.trim(), devCode: r['devCode'] as String?, at: DateTime.now());
  }

  /// Saves the email with the code sent to it.
  Future<void> verifyEmail(String email, String code) async {
    final r = await api.put('/me/email', {'email': email.trim(), 'code': code});
    user = AppUser.fromJson((r as Map).cast<String, dynamic>());
    pendingEmail = null;
    notifyListeners();
  }

  /// The "verify your email" pop-up shows each time the app is opened and after every sign-in, until it is done.
  bool emailPromptShown = false;

  /// The "add your mobile number" reminder shows once each time the app is opened.
  bool phonePromptShown = false;

  /// Fetches everything that belongs to the signed-in account.
  Future<void> refreshAccount() async {
    final r = await Future.wait([
      api.get('/me'),
      api.get('/me/addresses'),
      api.get('/me/wishlist'),
      api.get('/me/preferences'),
      api.get('/orders'),
      api.get('/me/notifications'),
    ]);
    user = AppUser.fromJson((r[0] as Map).cast<String, dynamic>());
    addresses = (r[1] as List).map((e) => Address.fromJson((e as Map).cast<String, dynamic>())).toList();
    wishlist = (r[2] as List).map((e) => (e as Map)['slug'] as String).toList();
    _applyPrefs((r[3] as Map).cast<String, dynamic>());
    orders = _orders(r[4] as List);
    _applyInbox((r[5] as Map).cast<String, dynamic>());
    if (selectedAddressId != null && !addresses.any((a) => a.id == selectedAddressId)) selectedAddressId = null;
    _changed();
    unawaited(pingLive());
    if (societyId != null && addresses.isEmpty) loadAreas().ignore(); // for [areaName]
    unawaited(Push.register(
      (token) async => api.put('/me/devices', {'token': token, 'platform': 'android'}),
      onMessage: (m) {
        unawaited(loadInbox());
        onPush?.call(m.notification?.title ?? 'RocksCart', m.notification?.body);
      },
      onOpen: (m) => onPushOpened?.call(m.data['orderId'] as String?),
    ));
  }

  /// Shows a notification that arrived while the app is open (set by the app shell).
  void Function(String title, String? body)? onPush;

  /// Opens the order a tapped notification is about (set by the app shell).
  void Function(String? orderId)? onPushOpened;

  /// Tells the shop this customer has it open ("Customers live now"). Sent once a minute by the app.
  Future<void> pingLive() async {
    if (user == null) return;
    try {
      await api.post('/me/live');
    } catch (_) {
      // Only a counter: never worth a message.
    }
  }

  void _applyPrefs(Map<String, dynamic> p) {
    societyId = p['societyId'] as String?;
    areaRequest = AreaRequest.fromJson(p['areaRequest']);
    if (societyId == null && areaRequest != null) areaNotListed = true;
    prefs = {for (final e in _prefFields.entries) e.key: p[e.value] as bool? ?? _defaultPrefs[e.key]!};
    final theme = p['theme'] == 'dark' ? ThemeMode.dark : ThemeMode.light;
    themeMode = theme;
  }

  void _applyInbox(Map<String, dynamic> j) {
    unreadCount = (j['unread'] as num?)?.toInt() ?? 0;
    inbox = ((j['items'] as List?) ?? const []).map((e) => InboxItem.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  /// Fetches prices, packs and stock again (after the server says something changed).
  Future<void> reloadCatalogue() async {
    try {
      await Catalogue.load(api);
      _fitCart();
    } catch (_) {
      // Keep what we have.
    }
  }

  // ---- Cart ---------------------------------------------------------------

  int getQty(String productId, int variantIndex) {
    for (final c in cart) {
      if (c.productId == productId && c.variantIndex == variantIndex) return c.qty;
    }
    return 0;
  }

  /// Most of one pack the cart may hold: what the stock allows next to the product's other packs in the cart
  /// (1 kg in stock is four 250 g packs, or two when a 500 g pack is in the cart), capped by the shop's per-item limit.
  int maxQty(String productId, int variantIndex) => _maxQty(cart, productId, variantIndex);

  static int _maxQty(List<CartItem> cart, String productId, int variantIndex) {
    final p = Catalogue.product(productId);
    if (p == null || variantIndex < 0 || variantIndex >= p.variants.length) return 0;
    final v = p.variants[variantIndex];
    final most = min(v.maxQuantity, shopConfig.maxQuantityPerItem);
    if (p.available == null || v.stockUsage == 0) return most;
    var left = p.available!;
    for (final c in cart) {
      if (c.productId == productId && c.variantIndex != variantIndex && c.variantIndex < p.variants.length) {
        left -= p.variants[c.variantIndex].stockUsage * c.qty;
      }
    }
    return max(0, min(most, left ~/ v.stockUsage));
  }

  /// Someone else may have bought the last packs: brings the cart back to what is in stock and says so.
  void _fitCart() {
    final fitted = <CartItem>[];
    final changed = <String>{};
    for (final c in cart) {
      final p = Catalogue.product(c.productId);
      final qty = p == null ? c.qty : min(c.qty, _maxQty(fitted, c.productId, c.variantIndex));
      if (qty > 0) fitted.add(c.withQty(qty));
      if (qty < c.qty) changed.add(p!.name);
    }
    if (changed.isEmpty) return notifyListeners();
    cart = fitted;
    _changed();
    onError?.call('${changed.join(', ')}: less in stock now, so we changed your cart');
  }

  /// Shown when the stock allows no more of a pack.
  void sayOutOfStock(String productId, int variantIndex) {
    final p = Catalogue.product(productId);
    final perOrder = p != null && variantIndex < p.variants.length && maxQty(productId, variantIndex) >= shopConfig.maxQuantityPerItem;
    onError?.call(perOrder
        ? 'You can order up to ${shopConfig.maxQuantityPerItem} of this pack'
        : 'Out of stock. No more ${p?.name ?? 'of this item'} left');
  }

  void setQty(String productId, int variantIndex, int qty) {
    bool same(CartItem c) => c.productId == productId && c.variantIndex == variantIndex;
    final now = getQty(productId, variantIndex);
    final limit = maxQty(productId, variantIndex);
    if (qty > limit && qty > now) {
      sayOutOfStock(productId, variantIndex);
      if (limit <= now) return;
      qty = limit;
    }
    if (qty <= 0) {
      cart = cart.where((c) => !same(c)).toList();
    } else if (cart.any(same)) {
      cart = cart.map((c) => same(c) ? c.withQty(qty) : c).toList();
    } else {
      final p = Catalogue.product(productId);
      final vid = p == null ? '' : p.variants[variantIndex].id;
      cart = [...cart, CartItem(productId: productId, variantIndex: variantIndex, qty: qty, variantId: vid)];
    }
    _changed();
  }

  void addToCart(String productId, int variantIndex) => setQty(productId, variantIndex, getQty(productId, variantIndex) + 1);

  void clearCart() {
    cart = [];
    couponCode = null;
    _changed();
  }

  void applyCoupon(String? code) {
    couponCode = code;
    _changed();
  }

  List<CartLine> get cartLines {
    final lines = <CartLine>[];
    for (final c in cart) {
      final product = Catalogue.product(c.productId);
      if (product == null) continue;
      // Find the pack by its server id first, so a reordered list of packs keeps the right one.
      var i = c.variantId.isEmpty ? -1 : product.variants.indexWhere((v) => v.id == c.variantId);
      if (i < 0) i = c.variantIndex;
      if (i < 0 || i >= product.variants.length) continue;
      final item = i == c.variantIndex ? c : CartItem(productId: c.productId, variantIndex: i, qty: c.qty, variantId: c.variantId);
      lines.add(CartLine(item: item, product: product, variant: product.variants[i]));
    }
    return lines;
  }

  Coupon? get coupon => couponCode == null ? null : findCoupon(couponCode!);

  List<BillLine> get _billLines => cartLines.map((l) => BillLine(price: l.variant.price, mrp: l.variant.mrp, qty: l.qty)).toList();

  /// Add-to-order mode: the cart joins an order placed in the last half hour, with no delivery fee and no coupon.
  Order? get addOnOrder {
    if (addToOrderId == null) return null;
    final o = order(addToOrderId!);
    return o != null && canAddItems(o) ? o : null;
  }

  /// The bill shown in the app. The server works it out again when the order is placed.
  Bill get bill {
    final adding = addOnOrder != null;
    return computeBill(_billLines, coupon: adding ? null : coupon, adding: adding);
  }

  List<Map<String, dynamic>> get _orderItems => [
        for (final l in cartLines) {'variantId': l.variant.id, 'quantity': l.qty},
      ];

  /// Asks the server whether the coupon can be used on this cart. Returns null when it can,
  /// otherwise the reason to show.
  Future<String?> checkCoupon(String code) async {
    if (cart.isEmpty) return 'Add items to your cart first';
    try {
      await api.post('/orders/quote', {'items': _orderItems, 'couponCode': code.trim().toUpperCase()});
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  // ---- Wishlist -----------------------------------------------------------

  bool isWishlisted(String id) => wishlist.contains(id);

  Future<void> toggleWishlist(String id) async {
    final product = Catalogue.product(id);
    if (product == null) return;
    final adding = !wishlist.contains(id);
    final before = wishlist;
    wishlist = adding ? [id, ...wishlist] : wishlist.where((w) => w != id).toList();
    notifyListeners();
    try {
      if (adding) {
        await api.put('/me/wishlist/${product.uuid}');
      } else {
        await api.delete('/me/wishlist/${product.uuid}');
      }
    } catch (e) {
      wishlist = before;
      notifyListeners();
      _report(e);
    }
  }

  // ---- Delivery area --------------------------------------------------------

  /// Fetches the delivery list. Throws [ApiException] when it can't be loaded and there is no earlier list.
  Future<void> loadAreas() async {
    try {
      final r = await api.get('/delivery-areas') as List;
      areas = r.map((e) => Sector.fromJson((e as Map).cast<String, dynamic>())).toList();
      notifyListeners();
    } catch (_) {
      if (areas.isEmpty) rethrow;
    }
  }

  /// The chosen area as shown in the header, before there is a saved address.
  String? get areaName {
    final a = findArea(areas, societyId);
    return a == null ? null : '${a.society.name}, ${a.sector.name}';
  }

  bool get _hasDeliveryAddress => addresses.any((a) => a.canDeliver);

  /// Ask for the sector and society: nothing was chosen yet and no saved address is on the list.
  bool get needsArea => user != null && societyId == null && !areaNotListed && !_hasDeliveryAddress;

  /// Looking around only, because we don't deliver there yet.
  bool get outsideArea => user != null && areaNotListed && !_hasDeliveryAddress;

  Future<void> chooseArea(String id) async {
    await _patchPrefs({'societyId': id});
    areaNotListed = false;
    _changed();
  }

  /// Tells the shop where this customer lives. Throws [ApiException] when it is refused.
  Future<void> requestArea(AreaRequest where) async {
    areaRequest = AreaRequest.fromJson(await api.put('/me/area-request', where.toApi()));
    areaNotListed = true;
    _changed();
  }

  // ---- Addresses ----------------------------------------------------------

  Address? get defaultAddress {
    if (addresses.isEmpty) return null;
    return addresses.firstWhere((a) => a.isDefault, orElse: () => addresses.first);
  }

  Address? get selectedAddress {
    for (final a in addresses) {
      if (a.id == selectedAddressId) return a;
    }
    return defaultAddress;
  }

  Future<void> _reloadAddresses() async {
    final r = await api.get('/me/addresses') as List;
    addresses = r.map((e) => Address.fromJson((e as Map).cast<String, dynamic>())).toList();
    if (selectedAddressId != null && !addresses.any((a) => a.id == selectedAddressId)) selectedAddressId = null;
    _changed();
  }

  /// Adds a new address (empty id) or updates the one with the same id. Throws [ApiException] when it is refused.
  Future<Address> saveAddress(Address address) async {
    final body = address.toApi();
    final r = address.id.isEmpty ? await api.post('/me/addresses', body) : await api.put('/me/addresses/${address.id}', body);
    final saved = Address.fromJson((r as Map).cast<String, dynamic>());
    areaNotListed = false;
    await _reloadAddresses();
    return saved;
  }

  /// Returns false (after showing why) when the server refused.
  Future<bool> deleteAddress(String id) async {
    try {
      await api.delete('/me/addresses/$id');
      if (selectedAddressId == id) selectedAddressId = null;
      await _reloadAddresses();
      return true;
    } catch (e) {
      _report(e);
      return false;
    }
  }

  Future<bool> setDefaultAddress(String id) async {
    final a = addresses.where((a) => a.id == id).firstOrNull;
    if (a == null) return false;
    try {
      await api.put('/me/addresses/$id', a.copyWith(isDefault: true).toApi());
      await _reloadAddresses();
      return true;
    } catch (e) {
      _report(e);
      return false;
    }
  }

  void selectAddress(String id) {
    selectedAddressId = id;
    _changed();
  }

  // ---- Orders -------------------------------------------------------------

  List<Order> _orders(List list) => list
      .map((e) => Order.fromJson((e as Map).cast<String, dynamic>(), variantIndex: Catalogue.variantIndex, media: api.media))
      .toList();

  Order _one(Object? json) => Order.fromJson((json as Map).cast<String, dynamic>(), variantIndex: Catalogue.variantIndex, media: api.media);

  /// Finds an order by its id or its number ("101").
  Order? order(String id) {
    for (final o in orders) {
      if (o.id == id || o.number == id) return o;
    }
    return null;
  }

  void _putOrder(Order o) {
    final exists = orders.any((x) => x.id == o.id);
    orders = exists ? orders.map((x) => x.id == o.id ? o : x).toList() : [o, ...orders];
    notifyListeners();
  }

  Future<void> loadOrders() async {
    if (user == null) return;
    ordersLoading = orders.isEmpty;
    notifyListeners();
    try {
      orders = _orders(await api.get('/orders', query: {'limit': '100'}) as List);
    } catch (e) {
      _report(e);
    } finally {
      ordersLoading = false;
      notifyListeners();
    }
  }

  /// Fetches one order again (status, rider, timeline). Returns null if it can't be loaded.
  Future<Order?> loadOrder(String id) async {
    final known = order(id);
    try {
      final o = _one(await api.get('/orders/${known?.id ?? id}'));
      _putOrder(o);
      return o;
    } on ApiException catch (e) {
      if (!e.isNetwork && e.status != 404) _report(e);
      return null;
    }
  }

  /// The checkout that got no clear answer from the server, and its key. Trying the same cart again
  /// reuses the key, so an order that did go through is returned instead of being placed twice.
  String? _openCheckout, _openCheckoutKey;

  Future<Order> _checkout(String path, Map<String, Object?> body) async {
    final attempt = '$path ${jsonEncode(body)}';
    if (_openCheckout != attempt) {
      _openCheckout = attempt;
      _openCheckoutKey = api.newIdempotencyKey();
    }
    try {
      final placed = _one(await api.post(path, body, {'Idempotency-Key': _openCheckoutKey!}));
      _openCheckout = null;
      return placed;
    } on ApiException catch (e) {
      if (!e.isNetwork && e.status < 500) _openCheckout = null; // refused: nothing was placed
      rethrow;
    }
  }

  /// Places the cart as an order and returns its id. Inside the add-items window the cart
  /// joins the earlier order instead. [paymentMethod] is "upi" or "card".
  /// The order still has to be paid with [payOnline] when [needsPayment] says so.
  /// Throws [ApiException] when the server refuses (stock, coupon, address…).
  Future<String> placeOrder(String paymentMethod) async {
    final items = _orderItems;
    if (items.isEmpty) throw ApiException(400, 'cart_empty', 'Your cart is empty.');
    final target = addOnOrder;
    final Order placed;
    if (target != null) {
      placed = await _checkout('/orders/${target.id}/additions', {'items': items, 'paymentMethod': paymentMethod});
    } else {
      final addr = selectedAddress;
      if (addr == null) throw ApiException(400, 'address_required', 'Add a delivery address first.');
      placed = await _checkout('/orders', {
        'items': items,
        'addressId': addr.id,
        'paymentMethod': paymentMethod,
        if (coupon != null) 'couponCode': coupon!.code,
      });
    }
    _putOrder(placed);
    cart = [];
    couponCode = null;
    addToOrderId = null;
    _changed();
    unawaited(reloadCatalogue()); // the packs just ordered are no longer in stock
    return placed.id;
  }

  /// The order, or items added to it, still wait for the money.
  bool needsPayment(String orderId) {
    final o = order(orderId);
    return o != null && (o.awaitingOnlinePayment || o.pendingAddition != null);
  }

  /// Pays an order, or the items added to it, through Razorpay, then refreshes it from the server.
  /// Throws [ApiException] when the payment did not complete.
  Future<void> payOnline(String orderId) async {
    try {
      await OnlinePayment(api).pay(orderId, phone: user?.phone.replaceAll(' ', ''), email: user?.email, name: user?.name);
    } finally {
      await loadOrder(orderId);
    }
  }

  void startAddItems(String orderId) {
    addToOrderId = orderId;
    couponCode = null;
    _changed();
  }

  void stopAddItems() {
    addToOrderId = null;
    _changed();
  }

  /// Puts an earlier order's items back in the cart, skipping what is no longer sold.
  void reorder(Order order) {
    final next = [...cart];
    var skipped = 0;
    for (final it in order.items) {
      final p = Catalogue.product(it.productId);
      final vi = it.variantIndex;
      if (p == null || vi < 0 || !p.variants[vi].inStock) {
        skipped++;
        continue;
      }
      final i = next.indexWhere((c) => c.productId == it.productId && c.variantIndex == vi);
      final limit = _maxQty(next, it.productId, vi);
      if (limit == 0) {
        skipped++;
        continue;
      }
      if (i >= 0) {
        next[i] = next[i].withQty(min(next[i].qty + it.qty, limit));
      } else {
        next.add(CartItem(productId: it.productId, variantIndex: vi, qty: min(it.qty, limit), variantId: p.variants[vi].id));
      }
    }
    cart = next;
    _changed();
    if (skipped > 0) onError?.call('$skipped ${skipped == 1 ? 'item is' : 'items are'} no longer available');
  }

  // ---- Notifications inbox ------------------------------------------------

  Future<void> loadInbox() async {
    if (user == null) return;
    try {
      _applyInbox((await api.get('/me/notifications') as Map).cast<String, dynamic>());
      notifyListeners();
    } catch (e) {
      _report(e);
    }
  }

  Future<void> markInboxRead() async {
    if (unreadCount == 0) return;
    try {
      await api.post('/me/notifications/read', const {});
      unreadCount = 0;
      inbox = [for (final n in inbox) n.markedRead()];
      notifyListeners();
    } catch (_) {
      // Not worth bothering the customer about.
    }
  }

  // ---- Payments (labels kept on the phone; checkout offers what the shop accepts) ---------

  void addPayment({required String type, required String label, required String detail}) {
    payments = [...payments, PaymentMethod(id: _uid('p'), type: type, label: label, detail: detail, isDefault: payments.isEmpty)];
    _changed();
  }

  void removePayment(String id) {
    payments = payments.where((p) => p.id != id).toList();
    if (payments.isNotEmpty && !payments.any((p) => p.isDefault)) {
      payments = [payments.first.copyWith(isDefault: true), ...payments.skip(1)];
    }
    _changed();
  }

  void setDefaultPayment(String id) {
    payments = payments.map((p) => p.copyWith(isDefault: p.id == id)).toList();
    _changed();
  }

  // ---- Preferences & account ----------------------------------------------

  Future<void> _patchPrefs(Map<String, Object> body) async {
    if (user == null) return;
    final r = await api.patch('/me/preferences', body) as Map;
    _applyPrefs(r.cast<String, dynamic>());
    notifyListeners();
  }

  void setTheme(ThemeMode mode) {
    themeMode = mode;
    _changed();
    _patchPrefs({'theme': mode == ThemeMode.dark ? 'dark' : 'light'}).catchError((Object e) => _report(e));
  }

  bool pref(String key) => prefs[key] ?? false;

  Future<void> setPref(String key, bool value) async {
    final field = _prefFields[key];
    if (field == null) return;
    final before = prefs;
    prefs = {...prefs, key: value};
    notifyListeners();
    try {
      await _patchPrefs({field: value});
    } catch (e) {
      prefs = before;
      notifyListeners();
      _report(e);
    }
  }

  /// Saves the name. Throws [ApiException] when refused.
  /// The phone number is the sign-in and can't be changed here; the email goes through [verifyEmail].
  Future<void> updateUser({required String name}) async {
    if (user == null) return;
    final r = await api.patch('/me', {
      'name': name.trim(),
    });
    user = AppUser.fromJson((r as Map).cast<String, dynamic>());
    notifyListeners();
  }

  void _clearAccount() {
    user = null;
    emailPromptShown = false;
    pendingEmail = null;
    wishlist = [];
    addresses = [];
    selectedAddressId = null;
    orders = [];
    inbox = [];
    unreadCount = 0;
    addToOrderId = null;
    societyId = null;
    areaNotListed = false;
    areaRequest = null;
    prefs = Map.of(_defaultPrefs);
    _changed();
  }

  Future<void> logout() async {
    try {
      final pushToken = Push.takeToken();
      if (api.hasSession && pushToken != null) await api.post('/me/devices/remove', {'token': pushToken});
    } catch (_) {
      // Best effort: the server also drops tokens Firebase reports as gone.
    }
    try {
      if (api.hasSession) await api.post('/auth/logout');
    } catch (_) {
      // Signing out on the phone matters more than telling the server.
    }
    await api.clearSession();
    await GoogleAuth.signOut();
    _clearAccount();
  }

  /// Removes everything this phone keeps and signs out. The server keeps the account and its
  /// orders: deleting those is done by RocksCart support.
  /// Deletes the account on the server (name, phone, email, addresses), then clears this phone.
  /// Throws ApiException (for example orders_in_progress) and leaves the customer signed in if the server refuses.
  Future<void> deleteAccount() async {
    if (user != null) await api.delete('/me');
    await logout();
    themeMode = ThemeMode.light;
    cart = [];
    couponCode = null;
    payments = [];
    _changed();
  }
}
