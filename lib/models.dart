/// Data shapes shared by the catalogue, the store and the screens.
///
/// Every amount of money is a whole number of **paise** (₹1 = 100 paise), exactly as
/// the API sends it; [formatINR] turns it into rupees for display.
library;

/// Turns a media URL from the API into one the phone can load (see [Api.media]).
typedef MediaUrl = String Function(String? url);

String _plain(String? url) => url ?? '';

List<String> _strings(Object? v) => ((v as List?) ?? const []).map((e) => '$e').toList();

class Variant {
  const Variant({required this.label, required this.price, required this.mrp, this.id = '', this.maxQuantity = 50, this.stockUsage = 0});

  /// The variant's id on the server; orders are placed with it.
  final String id;
  final String label;

  /// Price and MRP in paise.
  final int price;
  final int mrp;

  /// Most of this pack one order may hold right now (0 = out of stock).
  final int maxQuantity;

  /// How much of the product's shared stock one pack takes (0 when the server does not say).
  final int stockUsage;

  bool get inStock => maxQuantity > 0;

  /// Whole-number discount percentage against the MRP.
  int get discountPercent => mrp > price ? (((mrp - price) / mrp) * 100).round() : 0;

  factory Variant.fromJson(Map<String, dynamic> j) => Variant(
        id: j['id'] as String? ?? '',
        label: j['label'] as String,
        price: (j['pricePaise'] as num).round(),
        mrp: (j['mrpPaise'] as num).round(),
        maxQuantity: (j['maxQuantity'] as num?)?.toInt() ?? 50,
        stockUsage: (j['stockUsage'] as num?)?.toInt() ?? 0,
      );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.localName,
    required this.category,
    required this.image,
    required this.variants,
    required this.description,
    required this.origin,
    required this.shelfLife,
    required this.inStock,
    required this.tags,
    required this.rating,
    required this.keywords,
    this.uuid = '',
    this.subcategory = '',
    this.varietyGroup,
    this.images = const [],
    this.available,
  });

  /// The product's slug ("tomato"). Screens, routes and the cart use it.
  final String id;

  /// The product's id on the server (the wishlist uses it).
  final String uuid;
  final String name, localName, category, subcategory, image, description, origin, shelfLife;
  final List<String> images;
  final List<Variant> variants;
  final bool inStock;

  /// Stock left (g, ml or pieces), shared by every pack size. Null when the server does not say.
  final int? available;
  final List<String> tags;
  final double rating;
  final List<String> keywords;

  /// Name of the "More types of…" group, when the product has other types.
  final String? varietyGroup;

  /// Pack shown on cards: the middle one of three, otherwise the first.
  int get defaultVariantIndex => variants.length == 3 ? 1 : 0;
  Variant get defaultVariant => variants[defaultVariantIndex];

  factory Product.fromJson(Map<String, dynamic> j, [MediaUrl media = _plain]) => Product(
        id: j['slug'] as String,
        uuid: j['id'] as String? ?? '',
        name: j['name'] as String,
        localName: j['localName'] as String? ?? '',
        category: j['category'] as String,
        subcategory: j['subcategory'] as String? ?? '',
        image: media(j['image'] as String?),
        images: _strings(j['images']).map(media).toList(),
        variants: (j['variants'] as List).map((v) => Variant.fromJson(v as Map<String, dynamic>)).toList(),
        description: j['description'] as String? ?? '',
        origin: j['origin'] as String? ?? '',
        shelfLife: j['shelfLife'] as String? ?? '',
        inStock: j['inStock'] as bool? ?? true,
        tags: _strings(j['tags']),
        rating: (j['rating'] as num?)?.toDouble() ?? 4.5,
        keywords: _strings(j['keywords']),
        varietyGroup: j['varietyGroup'] as String?,
        available: (j['available'] as num?)?.toInt(),
      );
}

/// Where a customer lives when we do not deliver there yet.
class AreaRequest {
  const AreaRequest({required this.sector, required this.society, required this.city});
  final String sector, society, city;

  static AreaRequest? fromJson(Object? j) =>
      j is Map ? AreaRequest(sector: j['sector'] as String, society: j['society'] as String, city: j['city'] as String) : null;

  Map<String, dynamic> toApi() => {'sector': sector, 'society': society, 'city': city};

  @override
  String toString() => '$society, $sector, $city';
}

class Category {
  const Category({required this.slug, required this.name, required this.tagline, required this.image, required this.banner, required this.tone});
  final String slug, name, tagline, image, banner, tone;

  factory Category.fromJson(Map<String, dynamic> j, [MediaUrl media = _plain]) => Category(
        slug: j['slug'] as String,
        name: j['name'] as String,
        tagline: j['tagline'] as String? ?? '',
        image: media(j['image'] as String?),
        banner: media(j['banner'] as String?),
        tone: j['tone'] as String? ?? 'brand',
      );
}

class PromoBanner {
  const PromoBanner({
    required this.id,
    required this.label,
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.image,
    required this.category,
    required this.tone,
    this.video,
  });
  final String id, label, title, subtitle, cta, image, category, tone;

  /// When set, the slide plays this video full-width; [image] is its still frame.
  final String? video;

  factory PromoBanner.fromJson(Map<String, dynamic> j, [MediaUrl media = _plain]) {
    final video = j['video'] as String?;
    return PromoBanner(
      id: j['id'] as String,
      label: j['label'] as String? ?? '',
      title: j['title'] as String? ?? '',
      subtitle: j['subtitle'] as String? ?? '',
      cta: j['cta'] as String? ?? '',
      image: media(j['image'] as String?),
      category: j['category'] as String? ?? '',
      tone: j['tone'] as String? ?? 'brand',
      video: video == null || video.isEmpty ? null : media(video),
    );
  }
}

class Subcategory {
  const Subcategory({required this.id, required this.name, required this.category, required this.productIds});
  final String id, name, category;
  final List<String> productIds;
}

class VarietyGroup {
  const VarietyGroup({required this.name, required this.productIds});
  final String name;
  final List<String> productIds;
}

class CartItem {
  const CartItem({required this.productId, required this.variantIndex, required this.qty, this.variantId = ''});
  final String productId;
  final int variantIndex;
  final int qty;

  /// Server id of the chosen pack, so the cart survives the packs being reordered.
  final String variantId;

  CartItem withQty(int q) => CartItem(productId: productId, variantIndex: variantIndex, qty: q, variantId: variantId);
  Map<String, dynamic> toJson() => {'productId': productId, 'variantIndex': variantIndex, 'qty': qty, 'variantId': variantId};
  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        productId: j['productId'] as String,
        variantIndex: j['variantIndex'] as int,
        qty: j['qty'] as int,
        variantId: j['variantId'] as String? ?? '',
      );
}

/// A cart item joined with its product and chosen pack.
class CartLine {
  const CartLine({required this.item, required this.product, required this.variant});
  final CartItem item;
  final Product product;
  final Variant variant;
  String get productId => item.productId;
  int get variantIndex => item.variantIndex;
  int get qty => item.qty;
}

/// "+919876543210" → "9876543210"; anything else is returned as it is.
String localMobile(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  return digits.length == 12 && digits.startsWith('91') ? digits.substring(2) : digits;
}

/// "9876543210" → "98765 43210", for display.
String prettyMobile(String phone) {
  final d = localMobile(phone);
  return d.length == 10 ? '${d.substring(0, 5)} ${d.substring(5)}' : phone;
}

/// A named amount on a bill (handling fee…) or taken off a refund, in paise.
class Charge {
  const Charge(this.name, this.amount);
  final String name;
  final int amount;

  static List<Charge> list(Object? json) => [
        for (final c in ((json as List?) ?? const []).whereType<Map>()) Charge('${c['name']}', (c['amountPaise'] as num?)?.toInt() ?? 0),
      ];
}

/// A society we deliver to, inside its [Sector].
class Society {
  const Society({required this.id, required this.name});
  final String id, name;
}

class Sector {
  const Sector({required this.id, required this.name, required this.societies});
  final String id, name;
  final List<Society> societies;

  factory Sector.fromJson(Map<String, dynamic> j) => Sector(
        id: j['id'] as String,
        name: j['name'] as String,
        societies: [
          for (final y in ((j['societies'] as List?) ?? const []).cast<Map>()) Society(id: y['id'] as String, name: y['name'] as String),
        ],
      );
}

/// The society with this id and its sector, when we still deliver there.
({Sector sector, Society society})? findArea(List<Sector> areas, String? societyId) {
  for (final s in areas) {
    for (final y in s.societies) {
      if (y.id == societyId) return (sector: s, society: y);
    }
  }
  return null;
}

class Address {
  const Address({
    required this.id,
    required this.label,
    required this.name,
    required this.mobile,
    required this.house,
    required this.street,
    required this.landmark,
    required this.city,
    required this.state,
    required this.pincode,
    required this.isDefault,
    this.societyId,
    this.canDeliver = true,
  });

  /// The chosen society; [street], [city] and [state] follow from it. Null on an address saved before we asked for it.
  final String? societyId;

  /// False when the society was never chosen or we stopped delivering there.
  final bool canDeliver;

  /// [label] is "Home", "Work" or "Other".
  final String id, label, name, mobile, house, street, landmark, city, state, pincode;
  final bool isDefault;

  String get formatted => [house, landmark, street, city, pincode.isEmpty ? state : '$state – $pincode'].where((s) => s.isNotEmpty).join(', ');

  Address copyWith({String? id, bool? isDefault}) => Address(
        id: id ?? this.id,
        label: label,
        name: name,
        mobile: mobile,
        house: house,
        street: street,
        landmark: landmark,
        city: city,
        state: state,
        pincode: pincode,
        isDefault: isDefault ?? this.isDefault,
        societyId: societyId,
        canDeliver: canDeliver,
      );

  /// Body for `POST/PUT /v1/me/addresses`.
  Map<String, dynamic> toApi() => {
        'label': label,
        'recipientName': name.trim(),
        'phone': localMobile(mobile),
        'house': house.trim(),
        if (societyId != null) 'societyId': societyId,
        if (landmark.trim().isNotEmpty) 'landmark': landmark.trim(),
        if (pincode.trim().isNotEmpty) 'pincode': pincode.trim(),
        'isDefault': isDefault,
      };

  factory Address.fromJson(Map<String, dynamic> j) => Address(
        id: j['id'] as String,
        label: j['label'] as String? ?? 'Home',
        name: j['recipientName'] as String? ?? '',
        mobile: prettyMobile(j['phone'] as String? ?? ''),
        house: j['house'] as String? ?? '',
        street: j['street'] as String? ?? '',
        landmark: j['landmark'] as String? ?? '',
        city: j['city'] as String? ?? '',
        state: j['state'] as String? ?? '',
        pincode: j['pincode'] as String? ?? '',
        isDefault: j['isDefault'] as bool? ?? false,
        societyId: j['societyId'] as String?,
        canDeliver: j['canDeliver'] as bool? ?? true,
      );
}

enum OrderStatus { placed, packed, outForDelivery, delivered, cancelled }

OrderStatus orderStatusFromApi(String? s) => switch (s) {
      'packed' => OrderStatus.packed,
      'out_for_delivery' => OrderStatus.outForDelivery,
      'delivered' => OrderStatus.delivered,
      'cancelled' => OrderStatus.cancelled,
      _ => OrderStatus.placed,
    };

extension OrderStatusX on OrderStatus {
  String get label => switch (this) {
        OrderStatus.placed => 'Order placed',
        OrderStatus.packed => 'Packed',
        OrderStatus.outForDelivery => 'Out for delivery',
        OrderStatus.delivered => 'Delivered',
        OrderStatus.cancelled => 'Cancelled',
      };
  bool get isActive => this == OrderStatus.placed || this == OrderStatus.packed || this == OrderStatus.outForDelivery;
}

class OrderItem {
  const OrderItem({
    required this.productId,
    required this.variantIndex,
    required this.qty,
    required this.price,
    this.variantId = '',
    this.name = '',
    this.variantLabel = '',
    this.image = '',
    this.addedLater = false,
  });

  /// Product slug, as in [Product.id].
  final String productId;
  final String variantId;

  /// Index of the pack in today's catalogue, or -1 when it is no longer sold.
  final int variantIndex;
  final int qty;

  /// Unit price in paise, as charged on the order.
  final int price;

  /// Name, pack and photo as they were when the order was placed.
  final String name, variantLabel, image;
  final bool addedLater;
}

class OrderEvent {
  const OrderEvent(this.status, this.at);
  final OrderStatus status;
  final DateTime at;
}

/// What came back to the customer when an order was cancelled.
class OrderRefund {
  const OrderRefund({required this.paid, required this.deductions, required this.amount, required this.sent});
  final int paid, amount;
  final List<Charge> deductions;

  /// False while the refund is still being sent.
  final bool sent;

  static OrderRefund? fromJson(Map? j) => j == null
      ? null
      : OrderRefund(
          paid: (j['paidPaise'] as num?)?.toInt() ?? 0,
          deductions: Charge.list(j['deductions']),
          amount: (j['amountPaise'] as num?)?.toInt() ?? 0,
          sent: j['status'] == 'sent',
        );
}

class Order {
  const Order({
    required this.id,
    required this.date,
    required this.items,
    required this.subtotal,
    required this.delivery,
    required this.discount,
    required this.total,
    required this.status,
    required this.address,
    required this.payment,
    String? number,
    this.addItemsUntil,
    this.serverCanAddItems,
    this.riderName,
    this.riderPhone,
    this.timeline = const [],
    this.couponCode,
    this.awaitingOnlinePayment = false,
    this.charges = const [],
    this.refund,
    this.pendingAddition,
  }) : number = number ?? id;

  /// [id] is the server's id (used in routes); [number] is what people see ("101").
  final String id, number, address, payment;
  final DateTime date;
  final List<OrderItem> items;

  /// Bill in paise.
  final int subtotal, delivery, discount, total;
  final OrderStatus status;

  /// End of the window for adding forgotten items, and whether the server allowed it when this was fetched.
  final DateTime? addItemsUntil;
  final bool? serverCanAddItems;
  final String? riderName, riderPhone, couponCode;
  final List<OrderEvent> timeline;

  /// Placed with UPI/card and the payment has not been confirmed yet.
  final bool awaitingOnlinePayment;

  /// Handling fee and other charges on the bill.
  final List<Charge> charges;
  final OrderRefund? refund;

  /// Amount to pay for items added later; they join the order once it is paid.
  final int? pendingAddition;

  int get itemCount => items.fold(0, (s, i) => s + i.qty);

  static const Map<String, String> _methods = {'cod': 'Cash', 'upi': 'UPI', 'card': 'Card'};

  /// Reads an order from the API. [variantIndex] finds a pack's place in today's catalogue.
  factory Order.fromJson(Map<String, dynamic> j, {int Function(String slug, String variantId)? variantIndex, MediaUrl media = _plain}) {
    final bill = (j['bill'] as Map?)?.cast<String, dynamic>() ?? const {};
    final addr = (j['address'] as Map?)?.cast<String, dynamic>() ?? const {};
    final payments = ((j['payments'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final rider = (j['rider'] as Map?)?.cast<String, dynamic>();
    final methods = payments.map((p) => _methods[p['method']] ?? '${p['method']}').toSet();
    DateTime? time(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
    return Order(
      id: j['id'] as String,
      number: j['number'] as String?,
      date: time(j['placedAt']) ?? DateTime.now(),
      status: orderStatusFromApi(j['status'] as String?),
      items: ((j['items'] as List?) ?? const []).map((e) {
        final i = e as Map<String, dynamic>;
        final slug = i['productSlug'] as String? ?? '';
        final vid = i['variantId'] as String? ?? '';
        return OrderItem(
          productId: slug,
          variantId: vid,
          variantIndex: variantIndex?.call(slug, vid) ?? -1,
          qty: (i['quantity'] as num).toInt(),
          price: (i['unitPricePaise'] as num).toInt(),
          name: i['name'] as String? ?? '',
          variantLabel: i['variantLabel'] as String? ?? '',
          image: media(i['image'] as String?),
          addedLater: i['addedLater'] as bool? ?? false,
        );
      }).toList(),
      subtotal: (bill['subtotalPaise'] as num?)?.toInt() ?? 0,
      delivery: (bill['deliveryFeePaise'] as num?)?.toInt() ?? 0,
      discount: (bill['discountPaise'] as num?)?.toInt() ?? 0,
      total: (bill['totalPaise'] as num?)?.toInt() ?? 0,
      couponCode: bill['couponCode'] as String?,
      charges: Charge.list(bill['charges']),
      refund: OrderRefund.fromJson(j['refund'] as Map?),
      pendingAddition: ((j['pendingAddition'] as Map?)?['amountPaise'] as num?)?.toInt(),
      address: addr.isEmpty ? '—' : '${addr['label'] ?? 'Address'} · ${addr['street'] ?? ''}',
      payment: methods.isEmpty ? 'Online' : methods.join(' + '),
      addItemsUntil: time(j['addItemsUntil']),
      serverCanAddItems: j['canAddItems'] as bool?,
      riderName: rider?['name'] as String?,
      riderPhone: rider?['phone'] as String?,
      awaitingOnlinePayment: j['status'] != 'cancelled' &&
          payments.any((p) => p['method'] != 'cod' && p['status'] == 'pending' && p['forAddedItems'] != true),
      timeline: ((j['timeline'] as List?) ?? const [])
          .map((e) => e as Map<String, dynamic>)
          .where((e) => time(e['at']) != null)
          .map((e) => OrderEvent(orderStatusFromApi(e['status'] as String?), time(e['at'])!))
          .toList(),
    );
  }
}

class PaymentMethod {
  const PaymentMethod({required this.id, required this.type, required this.label, required this.detail, required this.isDefault});

  /// [type] is "upi" or "card".
  final String id, type, label, detail;
  final bool isDefault;

  PaymentMethod copyWith({bool? isDefault}) =>
      PaymentMethod(id: id, type: type, label: label, detail: detail, isDefault: isDefault ?? this.isDefault);
  Map<String, dynamic> toJson() => {'id': id, 'type': type, 'label': label, 'detail': detail, 'isDefault': isDefault};
  factory PaymentMethod.fromJson(Map<String, dynamic> j) => PaymentMethod(
        id: j['id'] as String,
        type: j['type'] as String,
        label: j['label'] as String,
        detail: j['detail'] as String,
        isDefault: j['isDefault'] as bool? ?? false,
      );
}

class AppUser {
  const AppUser({required this.name, required this.phone, this.email, this.emailVerified = false, this.id = ''});
  final String id, name, phone;
  final String? email;

  /// True once the customer entered the code sent to [email], or signed in with Google.
  final bool emailVerified;

  /// Accounts made with Google have no mobile number until the customer adds one.
  bool get needsPhone => phone.isEmpty;

  /// Every order needs a verified email.
  bool get needsEmail => !emailVerified || (email ?? '').trim().isEmpty;

  /// Share of the profile filled in. A customer who just signed in with a mobile number starts at 60%.
  int get completionPercent => (phone.isNotEmpty ? 60 : 0) + (needsEmail ? 0 : 30) + (name.trim().isNotEmpty ? 10 : 0);

  AppUser copyWith({String? name, String? phone}) =>
      AppUser(id: id, name: name ?? this.name, phone: phone ?? this.phone, email: email, emailVerified: emailVerified);

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        phone: prettyMobile(j['phone'] as String? ?? ''),
        email: j['email'] as String?,
        emailVerified: j['emailVerified'] as bool? ?? j['email'] != null, // older servers do not say
      );
}

/// One message in the notifications inbox.
class InboxItem {
  const InboxItem({
    required this.id,
    required this.event,
    required this.title,
    required this.body,
    required this.read,
    required this.at,
    this.orderId,
    this.sentOnWhatsapp = false,
  });
  final String id, event, title, body;
  final String? orderId;
  final bool read, sentOnWhatsapp;

  InboxItem markedRead() =>
      InboxItem(id: id, event: event, title: title, body: body, read: true, at: at, orderId: orderId, sentOnWhatsapp: sentOnWhatsapp);
  final DateTime at;

  factory InboxItem.fromJson(Map<String, dynamic> j) => InboxItem(
        id: j['id'] as String,
        event: j['event'] as String? ?? '',
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        orderId: j['orderId'] as String?,
        read: j['read'] as bool? ?? false,
        sentOnWhatsapp: j['sentOnWhatsapp'] as bool? ?? false,
        at: DateTime.tryParse(j['createdAt'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      );
}
