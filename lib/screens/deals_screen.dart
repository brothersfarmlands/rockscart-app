import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../catalogue.dart';
import '../pricing.dart';
import '../theme.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/common.dart';
import '../widgets/responsive.dart';
import '../widgets/shop_widgets.dart';

/// Current deals and offers only – deliberately not a product catalogue.
class DealsScreen extends StatefulWidget {
  const DealsScreen({super.key});

  @override
  State<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends State<DealsScreen> {
  String? _copied;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return RcPage(
      cartBar: false,
      header: const RcTopBar(title: 'My Deals', subtitle: 'Fresh finds, extra savings', back: false),
      body: ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [
        BannerCarousel(banners: Catalogue.dealBanners.isNotEmpty ? Catalogue.dealBanners : Catalogue.banners),
        const SizedBox(height: 24),
        SectionHeader(title: 'Coupons & Offers', icon: Icons.local_offer_rounded, iconColor: c.sun),
        LayoutBuilder(builder: (context, box) {
          // Coupons sit side by side on the website, one per row on a phone.
          final cols = WebLayout.of(context) ? (box.maxWidth >= 1000 ? 3 : 2) : 1;
          final w = (box.maxWidth - 32 - 12 * (cols - 1)) / cols;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 12, children: [for (final coupon in coupons) SizedBox(width: w, child: _coupon(c, coupon))]),
          );
        }),
        const SizedBox(height: 12),
        const FreeDeliveryStrip(),
      ]),
    );
  }

  Widget _coupon(RcColors c, Coupon coupon) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: c.sunSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.sun.withValues(alpha: 0.3))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(coupon.title, style: display(16, color: c.primary)),
              const SizedBox(height: 4),
              Text(coupon.description, style: sans(12, color: c.mutedForeground)),
              const SizedBox(height: 8),
              Text(coupon.code, style: sans(14, weight: FontWeight.w800, color: c.primary)),
            ]),
          ),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: 'Copy ${coupon.code}',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: coupon.code));
                if (!mounted) return;
                setState(() => _copied = coupon.code);
                toast('${coupon.code} copied');
              },
              child: Container(
                width: 40,
                height: 40,
                decoration:
                    BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.primary.withValues(alpha: 0.25))),
                child: Icon(_copied == coupon.code ? Icons.check_rounded : Icons.copy_rounded, size: 18, color: c.primary),
              ),
            ),
          ),
        ]),
      );
}
