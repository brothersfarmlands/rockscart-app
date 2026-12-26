import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/shop_widgets.dart';
import 'cart_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String? _payment;
  bool _placing = false;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final lines = store.cartLines;
    final bill = store.bill;
    final addOn = store.addOnOrder;
    final selected = store.selectedAddress;

    // Only what the shop accepts right now (from the API); saved UPI ids and cards are shown as a reminder.
    String? saved(String type) {
      for (final p in store.payments) {
        if (p.type == type) return p.detail;
      }
      return null;
    }
    final options = <({String id, String label, String detail, IconData icon})>[
      for (final m in shopConfig.paymentMethods)
        switch (m) {
          'upi' => (id: 'upi', label: 'UPI', detail: saved('upi') ?? 'Google Pay, PhonePe, Paytm, BHIM & more', icon: Icons.smartphone_rounded),
          'card' => (id: 'card', label: 'Debit or credit card', detail: saved('card') ?? 'Visa, Mastercard, RuPay', icon: Icons.credit_card_rounded),
          _ => (id: 'cod', label: 'Cash on Delivery', detail: 'Pay with cash or UPI at your door', icon: Icons.payments_outlined),
        },
    ];
    if (options.isEmpty) options.add((id: 'cod', label: 'Cash on Delivery', detail: 'Pay with cash or UPI at your door', icon: Icons.payments_outlined));
    final payment = options.any((o) => o.id == _payment) ? _payment! : options.first.id;

    if (lines.isEmpty && !_placing) {
      // Nothing to check out: go back to the cart.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.back('/cart');
      });
      return const RcPage(nav: false, cartBar: false, body: SizedBox.shrink());
    }

    Future<void> place() async {
      final adding = addOn != null;
      if (!adding && selected == null) {
        showAddressForm(context);
        return;
      }
      setState(() => _placing = true);
      try {
        final id = await store.placeOrder(payment);
        if (!context.mounted) return;
        if (adding) toast('Items added to order #${store.order(id)?.number ?? ''}');
        if (!adding && payment != 'cod') {
          // The order is saved with stock held; now take the money through Razorpay.
          try {
            await store.payOnline(id);
          } catch (e) {
            if (!context.mounted) return;
            toast(e is ApiException ? e.message : 'The payment screen could not open. You can pay from this page.');
            Navigator.of(context).pushNamedAndRemoveUntil('/track/$id', (r) => r.settings.name == '/home');
            return;
          }
          if (!context.mounted) return;
        }
        Navigator.of(context).pushNamedAndRemoveUntil('/order-success/$id', (r) => r.settings.name == '/home');
      } on ApiException catch (e) {
        if (!context.mounted) return;
        setState(() => _placing = false);
        if (e.code.startsWith('coupon')) store.applyCoupon(null);
        if (e.code == 'add_items_closed' || e.code == 'order_closed') store.stopAddItems();
        toast(e.message);
        // Stock may have changed: fetch today's packs and limits again.
        if (const {'insufficient_stock', 'quantity_too_high', 'items_unavailable'}.contains(e.code)) {
          store.reloadCatalogue();
        }
      } catch (_) {
        if (!context.mounted) return;
        setState(() => _placing = false);
        toast('Something went wrong. Please try again.');
      }
    }

    return RcPage(
      nav: false,
      cartBar: false,
      header: RcTopBar(title: 'Checkout', subtitle: '${bill.itemCount} items · ${formatINR(bill.total)}', fallback: '/cart'),
      bottomBar: TotalButton(
        amount: bill.total,
        caption: 'PAYABLE',
        label: _placing ? (addOn != null ? 'Adding items…' : 'Placing order…') : (addOn != null ? 'Add to Order' : 'Place Order'),
        onPressed: _placing ? null : place,
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        const AddingToOrderNotice(),
        if (addOn == null) ...[
          Row(children: [
            Expanded(child: Text('Delivery address', style: display(16, color: c.primary))),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showAddressForm(context),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_rounded, size: 17, color: c.leaf),
                const SizedBox(width: 2),
                Text('Add new', style: sans(14, weight: FontWeight.w700, color: c.leaf)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          for (final a in store.addresses)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AddressCard(address: a, selected: selected?.id == a.id, onSelect: () => store.selectAddress(a.id)),
            ),
          if (store.addresses.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GestureDetector(
                onTap: () => showAddressForm(context),
                child: DashedBorder(
                  color: c.leaf.withValues(alpha: 0.5),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: Text('+ Add a delivery address', style: sans(14, weight: FontWeight.w700, color: c.leaf))),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
        ],
        RcCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Order summary', style: display(16, color: c.primary)),
            const SizedBox(height: 12),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  RcImage(l.product.image, width: 48, height: 48, radius: 8, cacheWidth: 150),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.product.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w700, color: c.foreground)),
                      Text('${l.variant.label} × ${l.qty}', style: sans(12, color: c.mutedForeground)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Text(formatINR(l.variant.price * l.qty), style: sans(14, weight: FontWeight.w700, color: c.foreground)),
                ]),
              ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => context.back('/cart'),
              child: Text('Edit cart', style: sans(12, weight: FontWeight.w700, color: c.leaf)),
            ),
          ]),
        ),
        const SizedBox(height: 24),
        Text('Payment method', style: display(16, color: c.primary)),
        const SizedBox(height: 12),
        RowsCard(children: [
          for (final o in options)
            Semantics(
              button: true,
              selected: payment == o.id,
              child: ColoredBox(
                color: payment == o.id ? c.leafSoft.withValues(alpha: 0.6) : Colors.transparent,
                child: InfoRow(icon: o.icon, title: o.label, text: o.detail, trailing: RadioDot(selected: payment == o.id), onTap: () => setState(() => _payment = o.id)),
              ),
            ),
        ]),
        const SizedBox(height: 24),
        BillSummary(bill: bill, couponCode: store.couponCode),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.verified_user_outlined, size: 16, color: c.leaf),
          const SizedBox(width: 6),
          Flexible(child: Text('Payments are 100% secure & encrypted', style: sans(12, weight: FontWeight.w600, color: c.mutedForeground))),
        ]),
      ]),
    );
  }
}
