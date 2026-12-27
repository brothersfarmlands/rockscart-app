import 'package:intl/intl.dart';

import 'models.dart';

/// Cart price rules: delivery fee, free-delivery limit, coupons and the add-items window.
/// The values come from the API (`GET /v1/config` and `/v1/coupons`) when the app starts;
/// the server checks every price again when the order is placed.
/// Screens must call these helpers instead of recomputing totals. Money is in paise.
class ShopConfig {
  const ShopConfig({
    this.deliveryFee = 2500,
    this.freeDeliveryMin = 19900,
    this.addItemsWindowMinutes = 30,
    this.maxQuantityPerItem = 50,
    this.paymentMethods = const [],
    this.charges = const [],
    this.deliveryTerms = '',
    this.popularSearches = const [],
    this.supportPhone,
    this.supportEmail,
    this.supportHours = '',
  });

  final int deliveryFee, freeDeliveryMin, addItemsWindowMinutes, maxQuantityPerItem;

  /// What checkout may offer: "upi", "card". Empty while the shop cannot take payments.
  final List<String> paymentMethods;

  /// Handling fee and other charges added to each new order.
  final List<Charge> charges;

  /// Delivery terms written by the Super Admin; empty when there are none.
  final String deliveryTerms;
  final List<String> popularSearches;
  final String? supportPhone, supportEmail;
  final String supportHours;

  factory ShopConfig.fromJson(Map<String, dynamic> j) {
    final support = (j['support'] as Map?)?.cast<String, dynamic>() ?? const {};
    final handling = (j['handlingFeePaise'] as num?)?.toInt() ?? 0;
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    return ShopConfig(
      deliveryFee: (j['deliveryFeePaise'] as num?)?.toInt() ?? 2500,
      freeDeliveryMin: (j['freeDeliveryMinPaise'] as num?)?.toInt() ?? 19900,
      addItemsWindowMinutes: (j['addItemsWindowMinutes'] as num?)?.toInt() ?? 30,
      maxQuantityPerItem: (j['maxQuantityPerItem'] as num?)?.toInt() ?? 50,
      paymentMethods: [for (final m in (j['paymentMethods'] as List?) ?? const []) if (paymentMethodNames.containsKey(m)) m as String],
      charges: [if (handling > 0) Charge('Handling fee', handling), ...Charge.list(j['extraCharges']).where((c) => c.amount > 0)],
      deliveryTerms: text(j['deliveryTerms']) ?? '',
      popularSearches: ((j['popularSearches'] as List?) ?? const []).cast<String>(),
      supportPhone: text(support['phone']),
      supportEmail: text(support['email']),
      supportHours: text(support['hours']) ?? '',
    );
  }
}

/// The rules in force; replaced when the catalogue loads.
ShopConfig shopConfig = const ShopConfig();

int get kDeliveryFee => shopConfig.deliveryFee;
int get kFreeDeliveryMin => shopConfig.freeDeliveryMin;

/// After an order is placed the customer may add forgotten items to it, with no extra delivery fee.
int get kAddItemsWindowMinutes => shopConfig.addItemsWindowMinutes;

class Coupon {
  const Coupon({
    required this.code,
    required this.title,
    required this.description,
    required this.minOrder,
    required this.percent,
    required this.value,
    this.maxDiscount,
    this.firstOrderOnly = false,
  });
  final String code, title, description;

  /// [minOrder] and [maxDiscount] are paise. [value] is a percentage when [percent], otherwise paise.
  final int minOrder, value;
  final bool percent;
  final int? maxDiscount;
  final bool firstOrderOnly;

  factory Coupon.fromJson(Map<String, dynamic> j) => Coupon(
        code: j['code'] as String,
        title: j['title'] as String? ?? j['code'] as String,
        description: j['description'] as String? ?? '',
        minOrder: (j['minOrderPaise'] as num?)?.toInt() ?? 0,
        percent: j['kind'] == 'percent',
        value: (j['value'] as num?)?.toInt() ?? 0,
        maxDiscount: (j['maxDiscountPaise'] as num?)?.toInt(),
        firstOrderOnly: j['firstOrderOnly'] as bool? ?? false,
      );
}

/// Coupons on offer right now.
List<Coupon> coupons = const [];

void setCoupons(List<Coupon> list) => coupons = list;

Coupon? findCoupon(String code) {
  final c = code.trim().toUpperCase();
  for (final coupon in coupons) {
    if (coupon.code == c) return coupon;
  }
  return null;
}

int deliveryFee(int subtotal) => (subtotal == 0 || subtotal >= kFreeDeliveryMin) ? 0 : kDeliveryFee;

int couponDiscount(Coupon? coupon, int subtotal) {
  if (coupon == null || subtotal < coupon.minOrder) return 0;
  if (!coupon.percent) return coupon.value < subtotal ? coupon.value : subtotal;
  final pct = (subtotal * coupon.value / 100).round();
  final max = coupon.maxDiscount;
  return max != null && pct > max ? max : pct;
}

DateTime _windowEnd(Order order) => order.addItemsUntil ?? order.date.add(Duration(minutes: kAddItemsWindowMinutes));

/// Time left to add items to [order]; zero once the window has closed.
Duration addItemsTimeLeft(Order order, [DateTime? now]) {
  final left = _windowEnd(order).difference(now ?? DateTime.now());
  return left.isNegative ? Duration.zero : left;
}

bool canAddItems(Order order, [DateTime? now]) =>
    order.serverCanAddItems != false &&
    order.status != OrderStatus.delivered &&
    order.status != OrderStatus.cancelled &&
    addItemsTimeLeft(order, now) > Duration.zero;

class BillLine {
  const BillLine({required this.price, required this.mrp, required this.qty});
  final int price, mrp, qty;
}

class Bill {
  const Bill({
    required this.subtotal,
    required this.mrpTotal,
    required this.delivery,
    required this.discount,
    required this.itemCount,
    this.charges = const [],
  });
  final int subtotal, mrpTotal, delivery, discount, itemCount;
  final List<Charge> charges;

  int get productSavings => mrpTotal - subtotal;
  int get total {
    final t = subtotal + delivery + charges.fold<int>(0, (s, c) => s + c.amount) - discount;
    return t < 0 ? 0 : t;
  }
}

/// [adding]: the lines join an earlier order, so the delivery fee and other charges are not taken again.
Bill computeBill(List<BillLine> lines, {Coupon? coupon, bool adding = false}) {
  final subtotal = lines.fold<int>(0, (s, l) => s + l.price * l.qty);
  return Bill(
    subtotal: subtotal,
    mrpTotal: lines.fold<int>(0, (s, l) => s + l.mrp * l.qty),
    delivery: adding ? 0 : deliveryFee(subtotal),
    charges: adding || subtotal == 0 ? const [] : shopConfig.charges,
    discount: couponDiscount(coupon, subtotal),
    itemCount: lines.fold<int>(0, (s, l) => s + l.qty),
  );
}

final NumberFormat _inr = NumberFormat.decimalPattern('en_IN');
final NumberFormat _inrPaise = NumberFormat('#,##,##0.00', 'en_IN');

/// Paise as rupees: 3800 → "₹38", 1250 → "₹12.50".
String formatINR(int paise) {
  final sign = paise < 0 ? '-' : '';
  final p = paise.abs();
  return p % 100 == 0 ? '$sign₹${_inr.format(p ~/ 100)}' : '$sign₹${_inrPaise.format(p / 100)}';
}

/// Display names for payment-method codes.
const Map<String, String> paymentMethodNames = {'upi': 'UPI', 'card': 'Card'};
