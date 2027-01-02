import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../models.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/phone_prompt.dart';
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
          _ => (id: 'card', label: 'Debit or credit card', detail: saved('card') ?? 'Visa, Mastercard, RuPay', icon: Icons.credit_card_rounded),
        },
    ];
    final payment = options.any((o) => o.id == _payment) ? _payment : options.firstOrNull?.id;
    final user = store.user;
    final hasEmail = !(user?.needsEmail ?? true);

    Future<void> verifyEmail() async {
      if (await sendToProfileForEmail(context)) toast('Email verified. You can place your order now.');
    }

    if (lines.isEmpty && !_placing) {
      // Nothing to check out: go back to the cart.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.back('/cart');
      });
      return const RcPage(nav: false, cartBar: false, body: SizedBox.shrink());
    }

    Future<void> place() async {
      final adding = addOn != null;
      if (payment == null) return;
      if (!adding) {
        if (!hasEmail) return verifyEmail();
        // An address from before we asked for the society is completed here once.
        final Address? address = store.selectedAddress;
        if (address == null || !address.canDeliver) {
          if (address != null) toast(address.societyId == null ? 'Please choose your sector and society' : "We don't deliver to this address right now");
          showAddressForm(context, address: address);
          return;
        }
        if (store.user?.needsPhone ?? true) {
          if (!await askForPhone(context) || !context.mounted) return;
        }
      }
      setState(() => _placing = true);
      try {
        final id = await store.placeOrder(payment);
        if (!context.mounted) return;
        if (store.needsPayment(id)) {
          // The order (or what was added to it) is saved with stock held; now take the money through Razorpay.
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
        if (adding) toast('Items added to order #${store.order(id)?.number ?? ''}');
        Navigator.of(context).pushNamedAndRemoveUntil('/order-success/$id', (r) => r.settings.name == '/home');
      } on ApiException catch (e) {
        if (!context.mounted) return;
        setState(() => _placing = false);
        if (e.code.startsWith('coupon')) store.applyCoupon(null);
        if (e.code == 'phone_required' || e.code == 'email_required' || e.code.startsWith('area_')) store.refreshAccount().ignore();
        if (e.code == 'add_items_closed' || e.code == 'order_closed') store.stopAddItems();
        if (e.code == 'email_required') {
          verifyEmail();
          return;
        }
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
        label: _placing ? (addOn != null ? 'Adding items…' : 'Placing order…') : (addOn != null ? 'Pay and Add' : 'Pay and Order'),
        onPressed: _placing || payment == null ? null : place,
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
          Text('Contact details', style: display(16, color: c.primary)),
          const SizedBox(height: 12),
          RowsCard(children: [
            InfoRow(
              icon: Icons.phone_outlined,
              title: 'Mobile number',
              text: user == null || user.needsPhone ? 'Needed for your order' : '+91 ${user.phone}',
              trailing: user == null || user.needsPhone ? RcButton(label: 'Add', size: RcButtonSize.sm, onPressed: () => askForPhone(context)) : null,
            ),
            InfoRow(
              icon: Icons.mail_outline_rounded,
              title: 'Email',
              text: hasEmail ? user!.email! : (user?.email ?? '').isEmpty ? 'Needed for your order' : '${user!.email!} · not verified yet',
              trailing: hasEmail ? null : RcButton(label: 'Verify', size: RcButtonSize.sm, onPressed: verifyEmail),
            ),
          ]),
          const SizedBox(height: 24),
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
        if (options.isEmpty)
          RcCard(child: Text('Online payment is not available right now. Please try again a little later.', style: sans(14, color: c.destructive))),
        if (options.isNotEmpty) RowsCard(children: [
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
        if (shopConfig.deliveryTerms.isNotEmpty)
          TextButton(
            onPressed: () => showRcSheet<void>(
              context,
              title: 'Delivery terms',
              builder: (sheet) => Text(shopConfig.deliveryTerms, style: sans(14, color: sheet.rc.foreground, height: 1.5)),
            ),
            child: const Text('Read the delivery terms'),
          ),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.verified_user_outlined, size: 16, color: c.leaf),
          const SizedBox(width: 6),
          Flexible(child: Text('Payments are 100% secure & encrypted', style: sans(12, weight: FontWeight.w600, color: c.mutedForeground))),
        ]),
      ]),
    );
  }
}
