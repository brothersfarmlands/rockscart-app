import 'api.dart';
import 'catalogue.dart';
import 'models.dart';
import 'pricing.dart';

/// The in-app chat assistant. Answers come from the API (`POST /v1/chat`), which knows the
/// customer's orders and the shop's current rules; when the server can't be reached the
/// app answers from its own copy of the catalogue and price rules instead.
class BotLink {
  const BotLink(this.label, this.route);
  final String label;

  /// Named route to open, e.g. `/orders` or `/track/101`.
  final String route;
}

class BotReply {
  const BotReply(this.text, {this.links = const [], this.products = const []});
  final String text;
  final List<BotLink> links;
  final List<Product> products;
}

const String botName = 'RocksCart Assistant';

const List<String> quickReplies = [
  'Where is my order?', 'Delivery charges', 'Offers & coupons', 'Refund or replace', 'Payment options', 'Talk to support',
];

const String welcomeMessage =
    "Namaste! I'm the RocksCart Assistant. Ask me about your order, delivery, offers, payments or any product.";

bool _has(String text, List<String> words) => words.any((w) => RegExp('\\b$w').hasMatch(text));

// Words that say nothing about which product the customer means.
const Set<String> _filler = {
  'the', 'and', 'for', 'you', 'have', 'has', 'got', 'any', 'sell', 'selling', 'price', 'prices', 'rate', 'cost', 'much',
  'how', 'what', 'whats', 'is', 'are', 'of', 'do', 'does', 'can', 'get', 'buy', 'want', 'need', 'some', 'available',
  'stock', 'show', 'find', 'me', 'please', 'fresh', 'today', 'with', 'your', 'there', 'kya', 'hai', 'chahiye',
};

List<Product> _findProducts(String text) {
  final words = text.split(' ').where((w) => w.length > 2 && !_filler.contains(w)).toList();
  if (words.isEmpty) return const [];
  final whole = Catalogue.search(words.join(' '));
  if (whole.isNotEmpty) return whole.take(3).toList();
  for (final w in words) {
    final hits = Catalogue.search(w);
    if (hits.isNotEmpty) return hits.take(3).toList();
  }
  return const [];
}

BotReply botReply(String message, {required List<Order> orders}) {
  final text = message.toLowerCase().replaceAll(RegExp(r'[^a-z0-9₹\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty) return const BotReply("Please type your question and I'll help right away.");

  if (_has(text, ['agent', 'human', 'support', 'call', 'executive', 'person', 'complain'])) {
    return const BotReply(
      'Our support team is available 7 am – 11 pm. You can call or email them from Help & Support.',
      links: [BotLink('Help & Support', '/help')],
    );
  }

  if (_has(text, ['refund', 'return', 'replace', 'damage', 'rotten', 'spoil', 'stale', 'bad', 'missing', 'wrong'])) {
    return const BotReply(
      "Sorry about that! Report the item within 24 hours from My Orders and we'll refund or replace it – no questions asked.",
      links: [BotLink('My Orders', '/orders')],
    );
  }

  if (_has(text, ['cancel'])) {
    return const BotReply(
      'To cancel an order, please contact our support team. They will tell you the refund amount; travelling and managing charges may be deducted.',
      links: [BotLink('Help & Support', '/help')],
    );
  }

  if (_has(text, ['order', 'track', 'status', 'where', 'arriv', 'reach'])) {
    if (orders.isEmpty) {
      return const BotReply('You have no orders yet. Once you place one, you can track it live here.',
          links: [BotLink('Start shopping', '/categories')]);
    }
    final latest = orders.firstWhere((o) => o.status.isActive, orElse: () => orders.first);
    if (latest.status.isActive) {
      return BotReply(
        'Your order ${latest.number} (${formatINR(latest.total)}) is: ${latest.status.label}. Most orders arrive within 15 minutes.',
        links: [BotLink('Track order', '/track/${latest.id}'), const BotLink('My Orders', '/orders')],
      );
    }
    return BotReply('Your latest order ${latest.number} (${formatINR(latest.total)}) is: ${latest.status.label}.',
        links: const [BotLink('My Orders', '/orders')]);
  }

  if (_has(text, ['coupon', 'offer', 'discount', 'deal', 'promo', 'code', 'cashback', 'sale'])) {
    final lines = coupons.map((c) => '• ${c.code} – ${c.title} (${c.description.toLowerCase()})').join('\n');
    return BotReply('Offers running right now:\n$lines\nApply a code in your cart.', links: const [BotLink('My Deals', '/deals')]);
  }

  if (_has(text, ['deliver', 'shipping', 'charge', 'fee', 'minimum', 'fast', 'time', 'late', 'slot'])) {
    return BotReply(
      'Most orders arrive within 15 minutes. Delivery is FREE on orders above ${formatINR(kFreeDeliveryMin)}; '
      'below that a ${formatINR(kDeliveryFee)} fee applies. There is no minimum order.',
      links: const [BotLink('My Deals', '/deals')],
    );
  }

  if (_has(text, ['pay', 'upi', 'card', 'cod', 'cash', 'wallet'])) {
    return const BotReply(
      'All orders are paid online: UPI, debit or credit card. We do not take cash on delivery.',
      links: [BotLink('Payment Settings', '/payments')],
    );
  }

  if (_has(text, ['address', 'location', 'pincode', 'area'])) {
    return const BotReply(
      'We deliver to the sectors and societies you can choose in the address form. To change your address after ordering, contact support before the order is packed.',
      links: [BotLink('Saved Addresses', '/addresses')],
    );
  }

  if (_has(text, ['whatsapp', 'notification', 'alert', 'sms'])) {
    return const BotReply(
      'You can choose order updates and offers on WhatsApp, and other alerts, in Notification Preferences.',
      links: [BotLink('Notification Preferences', '/notifications')],
    );
  }

  final found = _findProducts(text);
  if (found.isNotEmpty) {
    final lines = found.map((p) {
      final v = p.variants.first;
      return '• ${p.name} – ${formatINR(v.price)} for ${v.label}${p.inStock ? '' : ' (out of stock)'}';
    }).join('\n');
    return BotReply("Here's what I found:\n$lines", products: found);
  }

  if (_has(text, ['hi', 'hello', 'hey', 'namaste', 'hii', 'good'])) {
    return const BotReply('Hello! How can I help you today? You can ask about your order, delivery, offers or a product.');
  }

  if (_has(text, ['thank', 'thanks', 'ok', 'okay', 'great', 'bye'])) {
    return const BotReply('Happy to help! Enjoy your fresh groceries. 🥬');
  }

  return const BotReply(
    "Sorry, I didn't get that. I can help with orders, delivery, offers, refunds, payments and products – or connect you to our support team.",
    links: [BotLink('Help & Support', '/help')],
  );
}

/// API screen name → app route.
String? _route(Map link) {
  final screen = '${link['screen']}';
  if (screen == 'track') return link['orderId'] == null ? '/orders' : '/track/${link['orderId']}';
  const known = {'help', 'orders', 'deals', 'payments', 'addresses', 'notifications', 'categories', 'wishlist', 'profile', 'cart', 'home'};
  return known.contains(screen) ? '/$screen' : null;
}

/// Asks the server; falls back to [botReply] when it can't be reached.
Future<BotReply> askBot(Api api, String message, {required List<Order> orders}) async {
  try {
    final r = (await api.post('/chat', {'message': message.length > 500 ? message.substring(0, 500) : message}) as Map).cast<String, dynamic>();
    return BotReply(
      r['text'] as String? ?? '',
      links: [
        for (final l in ((r['links'] as List?) ?? const []).whereType<Map>())
          if (_route(l) != null) BotLink('${l['label']}', _route(l)!),
      ],
      products: [
        for (final p in ((r['products'] as List?) ?? const []).whereType<Map>())
          if (Catalogue.product('${p['slug']}') != null) Catalogue.product('${p['slug']}')!,
      ],
    );
  } on ApiException catch (e) {
    if (e.isNetwork || e.status >= 500) return botReply(message, orders: orders);
    return BotReply(e.message);
  }
}
