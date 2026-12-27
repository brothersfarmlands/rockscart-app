import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../catalogue.dart';
import '../models.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/responsive.dart';
import '../widgets/product_widgets.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.id});
  final String id;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  late final Product? _product = Catalogue.product(widget.id);
  late int _vi = _product?.defaultVariantIndex ?? 0;
  int _qty = 1;

  @override
  Widget build(BuildContext context) {
    final product = _product;
    if (product == null) return const NotFoundScreen();
    final c = context.rc;
    final store = context.watch<Store>();
    final v = product.variants[_vi];
    final inCart = store.getQty(product.id, _vi);
    // How many more of this pack fit in the cart.
    final room = max(0, store.maxQty(product.id, _vi) - inCart);
    final qty = min(_qty, max(1, room));
    final category = Catalogue.category(product.category);
    final varieties = Catalogue.varieties(product.id);
    final varietyIds = varieties.products.map((p) => p.id).toSet();
    final related = Catalogue.byCategory(product.category).where((p) => p.id != product.id && !varietyIds.contains(p.id)).toList();

    void add() {
      store.setQty(product.id, _vi, inCart + qty);
      toast('$qty × ${product.name} (${v.label}) added', actionLabel: 'View cart', onAction: () => navigatorKey.currentState?.pushNamed('/cart'));
    }

    return RcPage(
      nav: false,
      cartBar: false,
      safeTop: false,
      bottomBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (product.inStock)
          Row(children: [
            QuantityStepper(
              value: qty,
              large: true,
              width: 128,
              max: room,
              onLimit: () => store.sayOutOfStock(product.id, _vi),
              onChanged: (n) => setState(() => _qty = n < 1 ? 1 : n),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: room == 0
                  ? RcButton(label: 'Out of stock', kind: RcButtonKind.grey, expand: true, onPressed: () => store.sayOutOfStock(product.id, _vi))
                  : RcButton(label: 'Add · ${formatINR(v.price * qty)}', icon: Icons.shopping_bag_outlined, expand: true, onPressed: add),
            ),
          ])
        else
          const RcButton(label: 'Currently out of stock', kind: RcButtonKind.soft, expand: true, onPressed: null),
        if (inCart > 0)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.go('/cart'),
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('$inCart of this pack already in cart · View cart →', textAlign: TextAlign.center, style: sans(12, weight: FontWeight.w700, color: c.leaf)),
            ),
          ),
      ]),
      body: ListView(padding: EdgeInsets.zero, children: [
        Stack(children: [
          // On the website the photo keeps its shape at a laptop-friendly height.
          if (WebLayout.of(context))
            SizedBox(height: 460, child: Center(child: AspectRatio(aspectRatio: 1, child: RcImage(product.image, cacheWidth: 900, radius: 24))))
          else
            AspectRatio(aspectRatio: 1, child: RcImage(product.image, cacheWidth: 900)),
          Positioned(
            left: 16,
            right: 16,
            top: MediaQuery.paddingOf(context).top + 12,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              RcBackButton(fallback: '/category/${product.category}'),
              WishlistButton(productId: product.id, large: true),
            ]),
          ),
          if (v.discountPercent > 0)
            Positioned(
              left: 16,
              bottom: 36,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: c.sun, borderRadius: BorderRadius.circular(8)),
                child: Text('${v.discountPercent}% OFF', style: display(12, color: c.onSun)),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            child: Container(height: 24, decoration: BoxDecoration(color: c.background, borderRadius: const BorderRadius.vertical(top: Radius.circular(32)))),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (category != null)
              GestureDetector(
                onTap: () => context.go('/category/${category.slug}'),
                child: Text(category.name.toUpperCase(), style: sans(12, weight: FontWeight.w800, color: c.leaf, spacing: 1.4)),
              ),
            const SizedBox(height: 4),
            Semantics(header: true, child: Text(product.name, style: display(24, color: c.primary))),
            Text('${product.localName} · ${v.label}', style: sans(14, color: c.mutedForeground)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Pill('${product.rating} rating', icon: Icons.star_rounded, iconColor: c.sun, background: c.sunSoft, color: c.foreground, size: 12),
              Pill('15 min delivery', icon: Icons.schedule_rounded, background: c.secondary, size: 12),
              if (product.inStock)
                Pill('In stock', icon: Icons.check_circle_outline_rounded, iconColor: c.leaf, size: 12)
              else
                Pill('Out of stock', icon: Icons.cancel_outlined, background: c.destructive.withValues(alpha: 0.1), color: c.destructive, size: 12),
            ]),
            const SizedBox(height: 12),
            PriceDisplay(price: v.price, mrp: v.mrp, large: true, showOff: true),
            Text('Inclusive of all taxes', style: sans(11, color: c.mutedForeground)),
            const SizedBox(height: 20),
            Text('Select quantity', style: display(14, color: c.primary)),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, box) {
              final w = (box.maxWidth - 16) / 3;
              return Wrap(spacing: 8, runSpacing: 12, children: [
                for (var i = 0; i < product.variants.length; i++)
                  Semantics(
                    button: true,
                    selected: _vi == i,
                    child: GestureDetector(
                      onTap: () => setState(() => _vi = i),
                      child: Stack(clipBehavior: Clip.none, children: [
                        Container(
                          width: w,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          decoration: BoxDecoration(
                            color: _vi == i ? c.leafSoft : c.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _vi == i ? c.leaf : c.border, width: 2),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(product.variants[i].label, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(12, weight: FontWeight.w700, color: c.foreground)),
                            Text(formatINR(product.variants[i].price), style: display(14, color: c.foreground)),
                          ]),
                        ),
                        if (product.variants[i].discountPercent > 0)
                          Positioned(
                            right: 8,
                            top: -8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(color: c.sun, borderRadius: BorderRadius.circular(4)),
                              child: Text('${product.variants[i].discountPercent}% OFF', style: sans(9, weight: FontWeight.w800, color: c.onSun)),
                            ),
                          ),
                      ]),
                    ),
                  ),
              ]);
            }),
            const SizedBox(height: 20),
          ]),
        ),
        if (varieties.products.isNotEmpty) ...[
          SectionHeader(title: 'More types of ${varieties.name}', subtitle: 'Compare and pick the one you need'),
          ProductRail(products: varieties.products),
          const SizedBox(height: 20),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: RcCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('About this product', style: display(14, color: c.primary)),
              const SizedBox(height: 6),
              Text(product.description, style: sans(14, color: c.mutedForeground, height: 1.55)),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _Fact(icon: Icons.place_outlined, label: 'Sourced from', value: product.origin)),
                const SizedBox(width: 12),
                Expanded(child: _Fact(icon: Icons.schedule_rounded, label: 'Shelf life', value: product.shelfLife)),
              ]),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: c.secondary, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(Icons.verified_outlined, size: 16, color: c.leaf),
                  const SizedBox(width: 6),
                  Expanded(child: Text('Quality checked & hygienically packed', style: sans(12, weight: FontWeight.w600, color: c.primary))),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        if (related.isNotEmpty && category != null) ...[
          SectionHeader(title: 'You may also like', actionLabel: 'See all', onAction: () => context.go('/category/${category.slug}')),
          ProductRail(products: related),
        ],
        const SizedBox(height: 24),
      ]),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 16, color: c.leaf),
      const SizedBox(width: 8),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: sans(12, color: c.mutedForeground)),
          Text(value, style: sans(12, weight: FontWeight.w700, color: c.foreground)),
        ]),
      ),
    ]);
  }
}
