import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import 'common.dart';
import 'shop_widgets.dart';

/// Screens at least this wide (tablets and laptops) get the website layout: a header with
/// the menu across the top, and no phone-style bottom bar.
const double kWebBreakpoint = 760;

/// Widest the content of a shopping page (home, categories, lists of products) grows.
const double kWideMaxWidth = 1280;

/// Widest a single-column page (cart, checkout, product, profile…) grows.
const double kNarrowMaxWidth = 860;

/// Marks a screen shown with the website layout.
class WebLayout extends InheritedWidget {
  const WebLayout({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<WebLayout>() != null;

  @override
  bool updateShouldNotify(WebLayout oldWidget) => false;
}

/// How a screen is laid out on a tablet or laptop.
enum PageKind {
  /// Many products: content up to [kWideMaxWidth].
  wide,

  /// One column of content: up to [kNarrowMaxWidth].
  narrow,

  /// Sign-in screens: brand panel on the left, the form on the right, no menu.
  auth,
}

/// Phones see the screen as it is. Tablets and laptops get a website: a full-width header
/// with the logo, menu, search and cart, and the page content below it.
class ResponsivePage extends StatelessWidget {
  const ResponsivePage({super.key, required this.kind, required this.child});
  final PageKind kind;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    if (width < kWebBreakpoint) return child;
    final c = context.rc;

    Widget sized(double w, Widget page) =>
        MediaQuery(data: mq.copyWith(size: Size(w, mq.size.height)), child: SizedBox(width: w, child: page));

    if (kind == PageKind.auth) {
      final formWidth = math.min(560.0, width * 0.55);
      return WebLayout(
        child: Material(
          color: c.background,
          child: Row(children: [
            const Expanded(child: _BrandPanel()),
            sized(formWidth, child),
          ]),
        ),
      );
    }

    final maxWidth = kind == PageKind.wide ? kWideMaxWidth : kNarrowMaxWidth;
    final contentWidth = math.min(width, maxWidth);
    return WebLayout(
      child: Material(
        color: c.background,
        child: Column(children: [
          const WebHeader(),
          Expanded(child: Center(child: sized(contentWidth, child))),
        ]),
      ),
    );
  }
}

/// Website header: logo, delivery info, menu, search box, and account and cart buttons.
class WebHeader extends StatelessWidget {
  const WebHeader({super.key});

  static const _menu = [
    ('/home', 'Home'),
    ('/categories', 'Categories'),
    ('/deals', 'Deals'),
    ('/orders', 'Orders'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final width = MediaQuery.sizeOf(context).width;
    final path = Uri.parse(ModalRoute.of(context)?.settings.name ?? '/').path;
    final showDelivery = width >= 1180;
    final showSearchBox = width >= 980;
    final items = store.bill.itemCount;

    Widget menuLink(String route, String label) {
      final active = path == route || (route == '/categories' && path.startsWith('/category'));
      return Semantics(
        button: true,
        selected: active,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            if (path != route) context.goTab(route);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: active ? c.primary.withValues(alpha: 0.08) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(label, style: sans(14, weight: active ? FontWeight.w800 : FontWeight.w600, color: active ? c.primary : c.foreground)),
          ),
        ),
      );
    }

    final address = store.selectedAddress;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: c.surface, border: Border(bottom: BorderSide(color: c.border)), boxShadow: c.cardShadow),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kWideMaxWidth),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(children: [
                Semantics(
                  link: true,
                  label: 'RocksCart home',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () => context.goTab('/home'),
                    child: const MouseRegion(cursor: SystemMouseCursors.click, child: RcLogo(width: 120, height: 44)),
                  ),
                ),
                if (showDelivery) ...[
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 190,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => context.go(store.addresses.isEmpty ? '/area' : '/addresses'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Row(children: [
                            Icon(Icons.bolt_rounded, size: 16, color: c.sun),
                            Text('Delivery in 15 mins', style: display(13, color: c.primary)),
                          ]),
                          Row(children: [
                            Flexible(
                              child: Text(
                                address == null ? (store.outsideArea ? "We don't deliver here yet" : store.areaName ?? 'Choose your area') : '${address.label} · ${address.street}',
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
                  ),
                ],
                const SizedBox(width: 12),
                for (final (route, label) in _menu) menuLink(route, label),
                const SizedBox(width: 12),
                if (showSearchBox)
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: 'Search products',
                      excludeSemantics: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.go('/search'),
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
                          child: Row(children: [
                            Icon(Icons.search_rounded, size: 20, color: c.primary),
                            const SizedBox(width: 10),
                            Expanded(child: Text(kSearchPlaceholder, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(13, color: c.mutedForeground))),
                          ]),
                        ),
                      ),
                    ),
                  )
                else ...[
                  const Spacer(),
                  CircleIconButton(icon: Icons.search_rounded, label: 'Search', onTap: () => context.go('/search')),
                ],
                const SizedBox(width: 8),
                CircleIconButton(
                  icon: Icons.notifications_none_rounded,
                  label: store.unreadCount > 0 ? 'Notifications, ${store.unreadCount} unread' : 'Notifications',
                  dot: store.unreadCount > 0,
                  onTap: () => context.go('/alerts'),
                ),
                const SizedBox(width: 8),
                ProfileProgress(icon: CircleIconButton(icon: Icons.person_outline_rounded, label: 'Profile', onTap: () => context.goTab('/profile'))),
                SizedBox(width: (store.user?.completionPercent ?? 100) < 100 ? 30 : 10),
                Semantics(
                  button: true,
                  label: items == 0 ? 'Cart, empty' : 'Cart, $items items',
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => context.go('/cart'),
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(12)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.shopping_cart_outlined, size: 19, color: c.onPrimary),
                        const SizedBox(width: 8),
                        Text(
                          items == 0 ? 'Cart' : '$items · ${formatINR(store.bill.subtotal)}',
                          style: sans(13, weight: FontWeight.w800, color: c.onPrimary),
                        ),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Left half of the sign-in screens on a big screen.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    const on = Colors.white;
    Widget point(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: on.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 20, color: c.sun),
            ),
            const SizedBox(width: 12),
            Flexible(child: Text(text, style: sans(15, weight: FontWeight.w600, color: on))),
          ]),
        );
    final green = RcColors.light.primary;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [green, Color.lerp(green, Colors.black, 0.3)!]),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 40),
      child: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: RcColors.light.background, borderRadius: BorderRadius.circular(18)),
                child: const RcLogo(width: 150, height: 56, plate: false),
              ),
              const SizedBox(height: 32),
              Text('Fresh groceries,\ndelivered in minutes.', style: display(32, color: on)),
              const SizedBox(height: 12),
              Text('Fruits, vegetables, dairy and daily essentials from your neighbourhood.', style: sans(15, color: on.withValues(alpha: 0.8))),
              const SizedBox(height: 32),
              point(Icons.bolt_rounded, 'Delivery in 15 minutes'),
              point(Icons.eco_rounded, 'Harvested in the last 24 hours'),
              point(Icons.local_shipping_outlined, 'Free delivery on orders above ₹199'),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Product grid columns for a given width: 2 on phones, up to 6 on laptops.
int productColumns(double width) => (width / 190).floor().clamp(2, 6);
