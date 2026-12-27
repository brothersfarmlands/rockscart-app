import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../catalogue.dart';
import '../models.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import 'common.dart';
import 'responsive.dart';

class QuantityStepper extends StatelessWidget {
  const QuantityStepper({super.key, required this.value, required this.onChanged, required this.max, required this.onLimit, this.large = false, this.width});
  final int value;
  final ValueChanged<int> onChanged;

  /// At [max] the + side turns grey, and tapping it calls [onLimit] to say why.
  final int max;
  final VoidCallback onLimit;
  final bool large;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final h = large ? 48.0 : 32.0;
    final full = value >= max;
    Widget button(IconData icon, String label, VoidCallback onTap, {bool grey = false}) => Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              width: h,
              height: h,
              color: grey ? c.greyed : null,
              child: Icon(icon, size: 17, color: grey ? c.mutedForeground : c.onLeaf),
            ),
          ),
        );
    return Container(
      width: width,
      height: h,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: c.leaf, borderRadius: BorderRadius.circular(large ? 16 : 8)),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, mainAxisSize: width == null ? MainAxisSize.min : MainAxisSize.max, children: [
        button(Icons.remove_rounded, 'Decrease quantity', () => onChanged(value - 1)),
        Flexible(child: Text('$value', maxLines: 1, style: sans(large ? 16 : 14, weight: FontWeight.w800, color: c.onLeaf))),
        button(Icons.add_rounded, 'Increase quantity', full ? onLimit : () => onChanged(value + 1), grey: full),
      ]),
    );
  }
}

/// "Add" button that turns into a quantity stepper once the pack is in the cart.
class AddToCartButton extends StatelessWidget {
  const AddToCartButton({super.key, required this.productId, required this.variantIndex, this.shadow = false});
  final String productId;
  final int variantIndex;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final product = Catalogue.product(productId);
    final qty = store.getQty(productId, variantIndex);
    final limit = store.maxQty(productId, variantIndex);
    Widget child;
    if (product != null && !product.inStock) {
      child = const RcButton(label: 'Sold out', onPressed: null, kind: RcButtonKind.soft, size: RcButtonSize.pill, width: 76);
    } else if (qty == 0 && limit == 0) {
      // This pack is sold out, or the other packs in the cart already take all the stock.
      child = RcButton(label: 'Add', kind: RcButtonKind.grey, size: RcButtonSize.pill, width: 76, onPressed: () => store.sayOutOfStock(productId, variantIndex));
    } else if (qty == 0) {
      child = RcButton(
        label: 'Add',
        kind: RcButtonKind.add,
        size: RcButtonSize.pill,
        width: 76,
        onPressed: () {
          store.setQty(productId, variantIndex, 1);
          toast('${product?.name ?? 'Item'} added to cart');
        },
      );
    } else {
      child = QuantityStepper(
        value: qty,
        width: 76,
        max: limit,
        onLimit: () => store.sayOutOfStock(productId, variantIndex),
        onChanged: (v) => store.setQty(productId, variantIndex, v),
      );
    }
    if (!shadow) return child;
    return DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), boxShadow: c.cardShadow), child: child);
  }
}

class WishlistButton extends StatelessWidget {
  const WishlistButton({super.key, required this.productId, this.large = false});
  final String productId;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final on = store.isWishlisted(productId);
    final size = large ? 44.0 : 32.0;
    return Semantics(
      button: true,
      label: on ? 'Remove from wishlist' : 'Add to wishlist',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          store.toggleWishlist(productId);
          toast(on ? 'Removed from wishlist' : 'Saved to wishlist');
        },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: c.surface.withValues(alpha: 0.92), shape: BoxShape.circle, boxShadow: c.cardShadow),
          child: Icon(on ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: large ? 21 : 17, color: on ? c.destructive : c.mutedForeground),
        ),
      ),
    );
  }
}

class PriceDisplay extends StatelessWidget {
  const PriceDisplay({super.key, required this.price, this.mrp, this.large = false, this.showOff = false});
  final int price;
  final int? mrp;
  final bool large, showOff;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final m = mrp ?? 0;
    final off = m > price ? (((m - price) / m) * 100).round() : 0;
    return Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(formatINR(price), style: display(large ? 24 : 14, color: c.foreground)),
      if (off > 0) Text(formatINR(m), style: sans(large ? 16 : 11, color: c.mutedForeground, decoration: TextDecoration.lineThrough)),
      if (showOff && off > 0) Text('$off% OFF', style: sans(large ? 14 : 11, weight: FontWeight.w800, color: c.leaf)),
    ]);
  }
}

/// Bottom sheet listing every pack size of a product with its own Add button.
void showVariantSheet(BuildContext context, Product product) {
  showRcSheet<void>(
    context,
    title: product.name,
    description: 'Choose a pack size',
    leading: RcImage(product.image, width: 56, height: 56, radius: 12, cacheWidth: 160),
    builder: (sheetContext) {
      final c = sheetContext.rc;
      return Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < product.variants.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(product.variants[i].label, style: sans(14, weight: FontWeight.w700, color: c.foreground)),
                  PriceDisplay(price: product.variants[i].price, mrp: product.variants[i].mrp, showOff: true),
                ]),
              ),
              AddToCartButton(productId: product.id, variantIndex: i),
            ]),
          ),
      ]);
    },
  );
}

/// Height of everything under a product card's square photo.
const double kProductCardInfoHeight = 124;

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final vi = product.defaultVariantIndex;
    final v = product.variants[vi];
    final saving = v.mrp > v.price ? v.mrp - v.price : 0;
    final multi = product.variants.length > 1;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.go('/product/${product.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 1,
          child: Stack(children: [
            Positioned.fill(
              child: Opacity(
                opacity: product.inStock ? 1 : 0.5,
                child: RcImage(product.image, radius: 16),
              ),
            ),
            Positioned(right: 6, top: 6, child: WishlistButton(productId: product.id)),
            Positioned(right: 8, bottom: 8, child: AddToCartButton(productId: product.id, variantIndex: vi, shadow: true)),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(6)),
            child: Text(formatINR(v.price), style: display(14, color: c.onPrimary)),
          ),
          if (saving > 0) ...[
            const SizedBox(width: 6),
            Text(formatINR(v.mrp), style: sans(12, color: c.mutedForeground, decoration: TextDecoration.lineThrough)),
          ],
        ]),
        SizedBox(
          height: 20,
          child: saving > 0
              ? Row(children: [
                  Text('${formatINR(saving)} OFF', style: sans(11, weight: FontWeight.w800, color: c.leaf)),
                  const SizedBox(width: 6),
                  Expanded(child: CustomPaint(size: const Size(double.infinity, 1), painter: _DashLine(c.border))),
                ])
              : null,
        ),
        SizedBox(
          height: 34,
          child: Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: sans(13, weight: FontWeight.w700, color: c.foreground, height: 1.25)),
        ),
        const SizedBox(height: 4),
        if (multi)
          Semantics(
            button: true,
            label: 'Choose pack size, ${v.label}',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showVariantSheet(context, product),
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 2, 2, 2),
                decoration: BoxDecoration(color: c.muted, borderRadius: BorderRadius.circular(6)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: Text(v.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(11, weight: FontWeight.w600, color: c.mutedForeground))),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: c.mutedForeground),
                ]),
              ),
            ),
          )
        else
          Text(v.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(11, weight: FontWeight.w600, color: c.mutedForeground)),
      ]),
    );
  }
}

class _DashLine extends CustomPainter {
  _DashLine(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, 0), Offset(x + 3, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DashLine old) => old.color != color;
}

/// Sideways-scrolling row of product cards.
class ProductRail extends StatelessWidget {
  const ProductRail({super.key, required this.products});
  final List<Product> products;

  static const double cardWidth = 150;

  @override
  Widget build(BuildContext context) {
    // On the website, mouse users get rows of products instead of a sideways scroller.
    if (WebLayout.of(context)) {
      return LayoutBuilder(builder: (context, box) {
        final width = box.maxWidth - 32;
        final cols = productColumns(width);
        final shown = products.take(cols * 2).toList();
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          gridDelegate: productGridDelegate(width),
          itemCount: shown.length,
          itemBuilder: (_, i) => ProductCard(product: shown[i]),
        );
      });
    }
    return _rail();
  }

  Widget _rail() => SizedBox(
        height: cardWidth + kProductCardInfoHeight,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: products.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) => SizedBox(width: cardWidth, child: ProductCard(product: products[i])),
        ),
      );
}

/// Layout for product grids: two columns on phones, more on tablets and laptops.
/// The card's height follows its width.
SliverGridDelegate productGridDelegate(double availableWidth, {double spacing = 12, double rowSpacing = 16}) {
  final cols = productColumns(availableWidth);
  final cell = (availableWidth - spacing * (cols - 1)) / cols;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: cols,
    crossAxisSpacing: spacing,
    mainAxisSpacing: rowSpacing,
    mainAxisExtent: cell + kProductCardInfoHeight,
  );
}

/// Two-column grid that sits inside another scrolling list.
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products, this.padding = const EdgeInsets.symmetric(horizontal: 16)});
  final List<Product> products;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: padding,
          gridDelegate: productGridDelegate(box.maxWidth - padding.horizontal),
          itemCount: products.length,
          itemBuilder: (_, i) => ProductCard(product: products[i]),
        ),
      );
}
