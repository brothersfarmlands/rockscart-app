import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../catalogue.dart';
import '../models.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/shop_widgets.dart';

List<(OrderStatus, String, String)> _steps(Order order) => [
      (OrderStatus.placed, 'Order placed', "We've received your order"),
      (OrderStatus.packed, 'Packed', 'Fresh items picked & packed'),
      (OrderStatus.outForDelivery, 'Out for delivery', '${order.riderName ?? 'Your delivery partner'} is on the way'),
      (OrderStatus.delivered, 'Delivered', 'Enjoy your fresh groceries!'),
    ];

/// Order details and live status, refreshed every 20 seconds while the order is on its way.
class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key, required this.id});
  final String id;

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  bool _paying = false;

  Future<void> _pay(Store store, Order order) async {
    setState(() => _paying = true);
    try {
      await store.payOnline(order.id);
      toast('Payment received. Thank you!');
    } catch (e) {
      toast(e is ApiException ? e.message : 'The payment screen could not open. Please try again.');
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Timer? _poll;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      final o = context.read<Store>().order(widget.id);
      if (o == null || o.status.isActive) _refresh();
    });
  }

  Future<void> _refresh() async {
    await context.read<Store>().loadOrder(widget.id);
    if (mounted && _loading) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final order = store.order(widget.id);
    if (order == null && _loading) {
      return const RcPage(nav: false, cartBar: false, header: RcTopBar(title: 'Track Order', fallback: '/orders'), body: Center(child: CircularProgressIndicator()));
    }
    if (order == null) {
      return RcPage(
        nav: false,
        cartBar: false,
        header: const RcTopBar(title: 'Track Order', fallback: '/orders'),
        body: EmptyState(
          icon: Icons.inventory_2_outlined,
          title: "We couldn't find this order",
          text: 'Check your connection, or find it in My Orders.',
          action: RcButton(label: 'See all orders', onPressed: () => context.goTab('/orders')),
        ),
      );
    }
    final steps = _steps(order);
    final current = steps.indexWhere((s) => s.$1 == order.status);
    DateTime? reachedAt(OrderStatus s) {
      for (final e in order.timeline.reversed) {
        if (e.status == s) return e.at;
      }
      return null;
    }
    final headline = switch (order.status) {
      OrderStatus.delivered => 'Delivered',
      OrderStatus.cancelled => 'Cancelled',
      OrderStatus.outForDelivery => 'On the way to you',
      OrderStatus.packed => 'Packed and ready',
      OrderStatus.placed => 'Order received',
    };
    Widget amount(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: Text(label, style: sans(14, color: c.mutedForeground))),
            const SizedBox(width: 8),
            Text(value, style: sans(14, weight: FontWeight.w600, color: c.foreground)),
          ]),
        );
    final refund = order.refund;
    return RcPage(
      nav: false,
      cartBar: false,
      header: RcTopBar(title: 'Order #${order.number}', subtitle: DateFormat('d MMM yyyy, h:mm a').format(order.date), fallback: '/orders'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c.brandGradient),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            OrderStatusBadge(status: order.status),
            const SizedBox(height: 12),
            Text(headline, style: display(24, color: c.onPrimary)),
            const SizedBox(height: 4),
            Row(children: [
              Icon(Icons.place_outlined, size: 14, color: c.onPrimary.withValues(alpha: 0.85)),
              const SizedBox(width: 4),
              Expanded(child: Text(order.address, style: sans(12, color: c.onPrimary.withValues(alpha: 0.85)))),
            ]),
          ]),
        ),
        if (order.status.isActive && order.riderName != null) ...[
          const SizedBox(height: 16),
          RcCard(
            child: Row(children: [
              IconTile(Icons.two_wheeler_rounded, size: 48, round: true, background: c.sunSoft, color: c.foreground),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(order.riderName!, style: sans(14, weight: FontWeight.w700, color: c.foreground)),
                  Text(
                    order.riderPhone == null ? 'Your delivery partner' : 'Your delivery partner · +91 ${prettyMobile(order.riderPhone!)}',
                    style: sans(12, color: c.mutedForeground),
                  ),
                ]),
              ),
              if (order.riderPhone != null)
                CircleIconButton(
                  icon: Icons.phone_outlined,
                  label: 'Copy delivery partner phone number',
                  background: c.secondary,
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: '+91${localMobile(order.riderPhone!)}'));
                    toast('Phone number copied');
                  },
                ),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        RcCard(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            for (var i = 0; i < steps.length; i++)
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Column(children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: i <= current ? c.leaf : c.surface,
                        shape: BoxShape.circle,
                        border: i <= current ? null : Border.all(color: c.border, width: 2),
                      ),
                      child: i <= current ? Icon(Icons.check_rounded, size: 17, color: c.onLeaf) : null,
                    ),
                    if (i < steps.length - 1) Expanded(child: Container(width: 2, color: i < current ? c.leaf : c.border)),
                  ]),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: i < steps.length - 1 ? 24 : 0),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(steps[i].$2, style: sans(14, weight: FontWeight.w700, color: i <= current ? c.primary : c.mutedForeground)),
                        Text(
                          [
                            steps[i].$3,
                            if (reachedAt(steps[i].$1) != null) DateFormat('h:mm a').format(reachedAt(steps[i].$1)!),
                          ].join(' · '),
                          style: sans(12, color: c.mutedForeground),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        RcCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Items in this order', style: display(14, color: c.primary)),
            const SizedBox(height: 12),
            for (final it in order.items)
              Builder(builder: (context) {
                final p = Catalogue.product(it.productId);
                final label = it.variantLabel.isNotEmpty
                    ? it.variantLabel
                    : p != null && it.variantIndex >= 0 && it.variantIndex < p.variants.length
                        ? p.variants[it.variantIndex].label
                        : '';
                final image = it.image.isNotEmpty ? it.image : p?.image ?? '';
                final name = it.name.isNotEmpty ? it.name : p?.name ?? 'Item';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(children: [
                    RcImage(image, width: 44, height: 44, radius: 8, cacheWidth: 140),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w700, color: c.foreground)),
                        Text('$label × ${it.qty}${it.addedLater ? ' · added later' : ''}', style: sans(12, color: c.mutedForeground)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Text(formatINR(it.price * it.qty), style: sans(14, weight: FontWeight.w700, color: c.foreground)),
                  ]),
                );
              }),
            const DashedDivider(),
            const SizedBox(height: 12),
            amount('Items', formatINR(order.subtotal)),
            amount('Delivery', order.delivery == 0 ? 'FREE' : formatINR(order.delivery)),
            for (final x in order.charges) amount(x.name, formatINR(x.amount)),
            if (order.discount > 0) amount('Coupon ${order.couponCode ?? ''}'.trim(), '– ${formatINR(order.discount)}'),
            Row(children: [
              Expanded(child: Text('Total · ${order.payment}', style: sans(14, weight: FontWeight.w700, color: c.primary))),
              const SizedBox(width: 8),
              Text(formatINR(order.total), style: display(15, color: c.primary)),
            ]),
          ]),
        ),
        if (refund != null) ...[
          const SizedBox(height: 16),
          RcCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Refund', style: display(14, color: c.primary)),
              const SizedBox(height: 12),
              amount('You paid', formatINR(refund.paid)),
              for (final d in refund.deductions) amount(d.name, '– ${formatINR(d.amount)}'),
              const DashedDivider(),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Text('Refund to you', style: sans(14, weight: FontWeight.w700, color: c.primary))),
                Text(formatINR(refund.amount), style: display(15, color: c.primary)),
              ]),
              if (refund.amount > 0) ...[
                const SizedBox(height: 8),
                Text(refund.sent ? 'Sent to where you paid from. It can take 5–7 working days to arrive.' : 'We are sending your refund.',
                    style: sans(12, color: c.mutedForeground)),
              ],
            ]),
          ),
        ],
        if (order.pendingAddition != null && order.status.isActive && !order.awaitingOnlinePayment) ...[
          const SizedBox(height: 16),
          RcButton(
            label: _paying ? 'Opening payment…' : 'Pay ${formatINR(order.pendingAddition!)} for added items',
            expand: true,
            onPressed: _paying ? null : () => _pay(store, order),
          ),
          const SizedBox(height: 6),
          Text('The items join your order once they are paid.', textAlign: TextAlign.center, style: sans(12, color: c.mutedForeground)),
        ],
        if (order.awaitingOnlinePayment) ...[
          const SizedBox(height: 16),
          RcButton(label: _paying ? 'Opening payment…' : 'Pay ${formatINR(order.total)} now', expand: true, onPressed: _paying ? null : () => _pay(store, order)),
          const SizedBox(height: 6),
          Text('Orders that are not paid close automatically after 30 minutes.', textAlign: TextAlign.center, style: sans(12, color: c.mutedForeground)),
        ],
        if (order.status.isActive) ...[
          const SizedBox(height: 16),
          Text('To cancel this order, please contact our support team.', textAlign: TextAlign.center, style: sans(12, color: c.mutedForeground)),
          TextButton(onPressed: () => context.go('/help'), child: const Text('Contact support')),
        ],
      ]),
    );
  }
}
