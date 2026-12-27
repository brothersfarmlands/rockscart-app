import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../catalogue.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/product_widgets.dart';
import '../widgets/shop_widgets.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  /// Applies [code] if it is valid for the cart; returns true when applied.
  /// The quick checks run on the phone; the server then confirms the rest (first order only, already used…).
  static Future<bool> tryApply(Store store, String code) async {
    final found = findCoupon(code);
    final subtotal = store.bill.subtotal;
    if (found == null) {
      toast('Invalid coupon code');
      return false;
    }
    if (subtotal < found.minOrder) {
      toast('Add ${formatINR(found.minOrder - subtotal)} more to use ${found.code}');
      return false;
    }
    final problem = await store.checkCoupon(found.code);
    if (problem != null) {
      toast(problem);
      return false;
    }
    store.applyCoupon(found.code);
    toast('${found.code} applied! You saved ${formatINR(couponDiscount(found, subtotal))}');
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final lines = store.cartLines;
    final bill = store.bill;
    final addOn = store.addOnOrder;
    final coupon = store.coupon;

    if (lines.isEmpty) {
      return RcPage(
        nav: false,
        cartBar: false,
        header: const RcTopBar(title: 'My Cart'),
        body: EmptyState(
          icon: Icons.shopping_cart_outlined,
          title: 'Your cart is empty',
          text: 'Fresh veggies, juicy fruits and wholesome dals are just a tap away.',
          action: RcButton(label: 'Start shopping', onPressed: () => context.restartAt('/home')),
        ),
      );
    }

    final toFree = kFreeDeliveryMin - bill.subtotal;
    final inCart = lines.map((l) => l.productId).toSet();
    return RcPage(
      nav: false,
      cartBar: false,
      header: RcTopBar(
        title: 'My Cart',
        subtitle: '${bill.itemCount} item${bill.itemCount > 1 ? 's' : ''}',
        right: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              store.clearCart();
              toast('Cart cleared');
            },
            child: Padding(padding: const EdgeInsets.all(6), child: Text('Clear', style: sans(12, weight: FontWeight.w700, color: c.destructive))),
          ),
        ],
      ),
      bottomBar: TotalButton(amount: bill.total, caption: 'TOTAL', label: 'Proceed to Checkout', chevron: true, onPressed: () {
        if (store.outsideArea) {
          toast("We don't deliver in your area yet");
          context.go('/area');
        } else {
          context.go('/checkout');
        }
      }),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const AddingToOrderNotice(),
            if (addOn == null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: c.secondary, borderRadius: BorderRadius.circular(16)),
                child: Column(children: [
                  Row(children: [
                    Icon(Icons.local_shipping_outlined, size: 20, color: c.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        toFree > 0
                            ? TextSpan(children: [
                                const TextSpan(text: 'Add '),
                                TextSpan(text: formatINR(toFree), style: sans(14, weight: FontWeight.w800, color: c.primary)),
                                const TextSpan(text: ' more for FREE delivery'),
                              ])
                            : TextSpan(children: [
                                TextSpan(text: 'Yay!', style: sans(14, weight: FontWeight.w800, color: c.primary)),
                                const TextSpan(text: " You've unlocked FREE delivery"),
                              ]),
                        style: sans(14, weight: FontWeight.w600, color: c.primary),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (bill.subtotal / kFreeDeliveryMin).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: c.surface,
                      valueColor: AlwaysStoppedAnimation(c.leaf),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
            ],
            RowsCard(children: [
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GestureDetector(
                      onTap: () => context.go('/product/${l.productId}'),
                      child: RcImage(l.product.image, width: 80, height: 80, radius: 12, cacheWidth: 240),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(l.product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w700, color: c.foreground, height: 1.25)),
                              Text(l.variant.label, style: sans(12, color: c.mutedForeground)),
                            ]),
                          ),
                          Semantics(
                            button: true,
                            label: 'Remove ${l.product.name}',
                            excludeSemantics: true,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => store.setQty(l.productId, l.variantIndex, 0),
                              child: Padding(padding: const EdgeInsets.only(left: 8, bottom: 8), child: Icon(Icons.delete_outline_rounded, size: 18, color: c.mutedForeground)),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              PriceDisplay(price: l.variant.price * l.qty, mrp: l.variant.mrp * l.qty),
                              Text('${formatINR(l.variant.price)} each', style: sans(11, color: c.mutedForeground)),
                            ]),
                          ),
                          QuantityStepper(
                            value: l.qty,
                            width: 88,
                            max: store.maxQty(l.productId, l.variantIndex),
                            onLimit: () => store.sayOutOfStock(l.productId, l.variantIndex),
                            onChanged: (v) => store.setQty(l.productId, l.variantIndex, v),
                          ),
                        ]),
                      ]),
                    ),
                  ]),
                ),
            ]),
            const SizedBox(height: 16),
            if (addOn == null) ...[
              if (coupon != null && bill.discount == 0)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: c.sunSoft, borderRadius: BorderRadius.circular(12)),
                  child: Text('${coupon.code} needs a minimum order of ${formatINR(coupon.minOrder)}. Add more items to use it.',
                      style: sans(12, weight: FontWeight.w600, color: c.foreground)),
                ),
              DashedBorder(
                color: c.leaf.withValues(alpha: 0.5),
                child: RcCard(
                  onTap: () => _showCoupons(context),
                  child: Row(children: [
                    Icon(Icons.confirmation_number_outlined, size: 24, color: c.leaf),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(store.couponCode != null ? '${store.couponCode} applied' : 'Apply coupon', style: sans(14, weight: FontWeight.w800, color: c.primary)),
                        Text(store.couponCode != null ? 'You save ${formatINR(bill.discount)}' : 'Save more with offers',
                            style: sans(12, color: store.couponCode != null ? c.leaf : c.mutedForeground)),
                      ]),
                    ),
                    if (store.couponCode != null)
                      Semantics(
                        button: true,
                        label: 'Remove coupon',
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => store.applyCoupon(null),
                          child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 20, color: c.mutedForeground)),
                        ),
                      )
                    else
                      Icon(Icons.chevron_right_rounded, size: 22, color: c.mutedForeground),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
            ],
            BillSummary(bill: bill, couponCode: store.couponCode),
          ]),
        ),
        const SizedBox(height: 24),
        const SectionHeader(title: "Don't forget these"),
        ProductRail(products: Catalogue.byTag('bestseller').where((p) => !inCart.contains(p.id)).toList()),
      ]),
    );
  }

  void _showCoupons(BuildContext context) {
    final store = context.read<Store>();
    showRcSheet<void>(
      context,
      title: 'Apply coupon',
      description: 'Cart value: ${formatINR(store.bill.subtotal)}',
      builder: (sheetContext) => _CouponSheet(store: store),
    );
  }
}

class _CouponSheet extends StatefulWidget {
  const _CouponSheet({required this.store});
  final Store store;

  @override
  State<_CouponSheet> createState() => _CouponSheetState();
}

class _CouponSheetState extends State<_CouponSheet> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _apply(String code) async {
    if (await CartScreen.tryApply(widget.store, code) && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final subtotal = widget.store.bill.subtotal;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: RcTextField(
            controller: _code,
            hint: 'Enter coupon code',
            capitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            onSubmitted: _apply,
            style: display(14, weight: FontWeight.w700, color: c.foreground, spacing: 1.5),
          ),
        ),
        const SizedBox(width: 8),
        RcButton(label: 'Apply', kind: RcButtonKind.leaf, size: RcButtonSize.md, onPressed: _code.text.trim().isEmpty ? null : () => _apply(_code.text)),
      ]),
      const SizedBox(height: 12),
      for (final coupon in coupons)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
          child: Row(children: [
            IconTile(Icons.confirmation_number_outlined, size: 44, background: c.sunSoft, color: c.foreground),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(coupon.code, style: display(14, color: c.foreground, spacing: 0.8)),
                Text('${coupon.title} · ${coupon.description}', style: sans(12, color: c.mutedForeground)),
                if (subtotal < coupon.minOrder)
                  Text('Add ${formatINR(coupon.minOrder - subtotal)} more', style: sans(11, weight: FontWeight.w600, color: c.destructive)),
              ]),
            ),
            const SizedBox(width: 8),
            RcButton(label: 'Apply', kind: RcButtonKind.add, size: RcButtonSize.pill, onPressed: subtotal >= coupon.minOrder ? () => _apply(coupon.code) : null),
          ]),
        ),
    ]);
  }
}

/// Wide button with the amount on the left and the action on the right.
class TotalButton extends StatelessWidget {
  const TotalButton({super.key, required this.amount, required this.caption, required this.label, required this.onPressed, this.chevron = false});
  final int amount;
  final String caption, label;
  final VoidCallback? onPressed;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return RcButton(
      label: label,
      expand: true,
      onPressed: onPressed,
      child: Row(children: [
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(formatINR(amount), style: display(16, weight: FontWeight.w700, color: c.onPrimary, height: 1.1)),
          Text(caption, style: sans(10, weight: FontWeight.w600, color: c.onPrimary.withValues(alpha: 0.75))),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: display(16, weight: FontWeight.w700, color: c.onPrimary))),
          ),
        ),
        if (chevron) Icon(Icons.chevron_right_rounded, size: 22, color: c.onPrimary),
      ]),
    );
  }
}
