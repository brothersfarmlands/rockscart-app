import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/shop_widgets.dart';

class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final order = context.watch<Store>().order(id);
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Text(label, style: sans(14, color: c.mutedForeground)),
            const SizedBox(width: 12),
            Expanded(child: Text(value, textAlign: TextAlign.right, style: sans(14, weight: FontWeight.w700, color: c.foreground))),
          ]),
        );
    return RcPage(
      nav: false,
      cartBar: false,
      safeTop: false,
      bottomBar: Column(mainAxisSize: MainAxisSize.min, children: [
        RcButton(label: 'Track Order', expand: true, onPressed: () => context.go('/track/$id')),
        const SizedBox(height: 12),
        RcButton(label: 'Continue Shopping', kind: RcButtonKind.outline, expand: true, onPressed: () => context.restartAt('/home')),
      ]),
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c.brandGradient)),
          padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 48, 24, 72),
          child: Column(children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.7, end: 1),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(color: c.sun, shape: BoxShape.circle, boxShadow: c.floatShadow),
                child: Icon(Icons.check_rounded, size: 52, color: c.onSun),
              ),
            ),
            const SizedBox(height: 24),
            Semantics(header: true, child: Text('Order placed!', style: display(24, color: c.onPrimary))),
            const SizedBox(height: 4),
            Text('Your fresh groceries are being packed with care.', textAlign: TextAlign.center, style: sans(14, color: c.onPrimary.withValues(alpha: 0.85))),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(color: c.onPrimary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(99)),
              child: Text('Order #${order?.number ?? ''}', style: display(14, weight: FontWeight.w700, color: c.onPrimary, spacing: 0.8)),
            ),
          ]),
        ),
        Transform.translate(
          offset: const Offset(0, -24),
          child: Container(
            decoration: BoxDecoration(color: c.background, borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              RcCard(
                child: Row(children: [
                  Icon(Icons.schedule_rounded, size: 32, color: c.leaf),
                  const SizedBox(width: 12),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Arriving in', style: sans(12, weight: FontWeight.w600, color: c.mutedForeground)),
                    Text('12–15 minutes', style: display(20, color: c.primary)),
                  ]),
                ]),
              ),
              if (order != null) ...[
                const SizedBox(height: 16),
                RcCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.place_outlined, size: 16, color: c.leaf),
                      const SizedBox(width: 8),
                      Expanded(child: Text(order.address, style: sans(14, color: c.foreground))),
                    ]),
                    row('Items', '${order.itemCount}'),
                    row('Payment', order.payment),
                    const SizedBox(height: 10),
                    const DashedDivider(),
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(order.payment == 'Cash on Delivery' ? 'To pay on delivery' : 'Order total', style: sans(14, weight: FontWeight.w700, color: c.primary)),
                      Text(formatINR(order.total), style: display(15, color: c.primary)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 16),
                AddItemsCard(order: order),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}
