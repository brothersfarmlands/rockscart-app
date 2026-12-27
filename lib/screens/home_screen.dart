import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../catalogue.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/common.dart';
import '../widgets/phone_prompt.dart';
import '../widgets/product_widgets.dart';
import '../widgets/responsive.dart';
import '../widgets/shop_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final address = store.selectedAddress;
    final user = store.user;
    const gap = SizedBox(height: 28);
    final web = WebLayout.of(context);
    return RcPage(
      safeTop: false,
      header: web ? null : Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c.headerGradient)),
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 12),
        child: Column(children: [
          Row(children: [
            const RcLogo(icon: true, width: 44, height: 44),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.go(store.addresses.isEmpty ? '/area' : '/addresses'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.bolt_rounded, size: 17, color: c.sun),
                    const SizedBox(width: 2),
                    Flexible(child: Text(store.outsideArea ? "We don't deliver here yet" : 'Delivery in 15 mins', maxLines: 1, overflow: TextOverflow.ellipsis, style: display(14, color: c.primary))),
                  ]),
                  Row(children: [
                    Flexible(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: address?.label ?? (store.outsideArea ? 'Choose another area' : store.areaName ?? 'Choose your area'), style: sans(12, weight: FontWeight.w700, color: c.foreground)),
                          if (address != null) TextSpan(text: ' · ${address.street}, ${address.city}'),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sans(12, color: c.mutedForeground),
                      ),
                    ),
                    Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: c.mutedForeground),
                  ]),
                ]),
              ),
            ),
            const SizedBox(width: 6),
            CircleIconButton(icon: Icons.search_rounded, label: 'Search', onTap: () => context.go('/search')),
            const SizedBox(width: 6),
            CircleIconButton(icon: Icons.chat_bubble_outline_rounded, label: 'Chat with us', onTap: () => context.go('/chat')),
            const SizedBox(width: 6),
            CircleIconButton(icon: Icons.notifications_none_rounded, label: store.unreadCount > 0 ? 'Notifications, ${store.unreadCount} unread' : 'Notifications', dot: store.unreadCount > 0, onTap: () => context.go('/alerts')),
          ]),
          const SizedBox(height: 12),
          const SearchLink(),
        ]),
      ),
      body: ListView(padding: EdgeInsets.only(top: web ? 24 : 8, bottom: web ? 32 : RcPage.cartBarSpace), children: [
        if (user != null) ...[
          const WelcomeSteps(),
          if (user.needsPhone) ...[const ProfileCompletionCard(), const SizedBox(height: 16)],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Namaste, '),
                TextSpan(text: user.name.split(' ').first, style: sans(14, weight: FontWeight.w700, color: c.primary)),
                const TextSpan(text: " 👋 What's on the menu today?"),
              ]),
              style: sans(14, color: c.mutedForeground),
            ),
          ),
          gap,
        ],
        BannerCarousel(banners: Catalogue.banners),
        gap,
        SectionHeader(title: 'Shop by Category', actionLabel: 'All', onAction: () => context.goTab('/categories')),
        const CategoryTabs(),
        gap,
        const FreeDeliveryStrip(),
        gap,
        SectionHeader(title: 'Best Sellers', subtitle: 'Most loved by your neighbours', icon: Icons.local_fire_department_rounded, iconColor: c.sun),
        ProductRail(products: Catalogue.byTag('bestseller')),
        gap,
        const SectionHeader(title: 'Fresh Arrivals', subtitle: 'Harvested in the last 24 hours', icon: Icons.eco_rounded),
        ProductRail(products: Catalogue.byTag('fresh')),
        gap,
        SectionHeader(title: 'Special Offers', subtitle: "Grab them before they're gone", icon: Icons.local_offer_rounded, iconColor: c.sun),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: coupons.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final coupon = coupons[i];
              return Container(
                width: 224,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: RcColors.sunGradient), borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(coupon.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(17, color: c.onSun)),
                  Text(coupon.description, maxLines: 1, style: sans(12, weight: FontWeight.w600, color: c.onSun.withValues(alpha: 0.8))),
                  const Spacer(),
                  DashedBorder(
                    color: c.onSun.withValues(alpha: 0.4),
                    radius: 8,
                    width: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(8)),
                      child: Text(coupon.code, style: display(12, color: c.onSun, spacing: 1.5)),
                    ),
                  ),
                ]),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        ProductRail(products: Catalogue.byTag('offer')),
        gap,
        const SectionHeader(title: 'Recommended for You', icon: Icons.auto_awesome_rounded),
        ProductGrid(products: Catalogue.byTag('recommended')),
        gap,
        Text('Freshness at your doorstep', textAlign: TextAlign.center, style: display(22, color: c.primary.withValues(alpha: 0.2))),
        const SizedBox(height: 4),
        Text('Made with 💚 for Indian kitchens', textAlign: TextAlign.center, style: sans(12, color: c.mutedForeground)),
        const SizedBox(height: 16),
      ]),
    );
  }
}
