import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../catalogue.dart';
import '../models.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/product_widgets.dart';

class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final items = store.wishlist.map(Catalogue.product).whereType<Product>().toList();
    return RcPage(
      header: RcTopBar(title: 'My Wishlist', subtitle: '${items.length} saved item${items.length == 1 ? '' : 's'}', fallback: '/profile'),
      body: items.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border_rounded,
              title: 'Your wishlist is empty',
              text: 'Tap the heart on any product to save it for later.',
              action: RcButton(label: 'Explore products', onPressed: () => context.goTab('/home')),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, RcPage.cartBarSpace),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final p = items[i];
                final vi = p.defaultVariantIndex;
                final v = p.variants[vi];
                return RcCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () => context.go('/product/${p.id}'),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    RcImage(p.image, width: 96, height: 96, radius: 12, cacheWidth: 280),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 96,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w700, color: c.foreground, height: 1.25)),
                                Text(v.label, style: sans(12, color: c.mutedForeground)),
                              ]),
                            ),
                            Semantics(
                              button: true,
                              label: 'Remove ${p.name} from wishlist',
                              excludeSemantics: true,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  store.toggleWishlist(p.id);
                                  toast('Removed from wishlist');
                                },
                                child: Padding(padding: const EdgeInsets.only(left: 8, bottom: 8), child: Icon(Icons.delete_outline_rounded, size: 18, color: c.mutedForeground)),
                              ),
                            ),
                          ]),
                          const Spacer(),
                          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Expanded(child: PriceDisplay(price: v.price, mrp: v.mrp, showOff: true)),
                            AddToCartButton(productId: p.id, variantIndex: vi),
                          ]),
                        ]),
                      ),
                    ),
                  ]),
                );
              },
            ),
    );
  }
}
