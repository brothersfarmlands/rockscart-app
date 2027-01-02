import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import 'responsive.dart';

/// Photo from the API (or a bundled asset), cropped to fill its box.
class RcImage extends StatelessWidget {
  const RcImage(this.path, {super.key, this.width, this.height, this.radius = 0, this.alignment = Alignment.center, this.cacheWidth = 400});
  final String path;
  final double? width, height;
  final double radius;
  final Alignment alignment;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    Widget broken(BuildContext _, Object __, StackTrace? ___) =>
        ColoredBox(color: c.muted, child: Icon(Icons.image_outlined, color: c.mutedForeground));
    final image = path.isEmpty
        ? ColoredBox(color: c.muted)
        : path.startsWith('http')
            ? Image.network(
                path,
                width: width,
                height: height,
                fit: BoxFit.cover,
                alignment: alignment,
                cacheWidth: cacheWidth,
                excludeFromSemantics: true,
                errorBuilder: broken,
                frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : ColoredBox(color: c.muted),
              )
            : Image.asset(
                path,
                width: width,
                height: height,
                fit: BoxFit.cover,
                alignment: alignment,
                cacheWidth: cacheWidth,
                excludeFromSemantics: true,
                errorBuilder: broken,
              );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: width, height: height, child: ColoredBox(color: c.cream, child: image)),
    );
  }
}

class RcLogo extends StatelessWidget {
  const RcLogo({super.key, this.icon = false, this.width, this.height, this.plate = true});
  final bool icon;
  final double? width, height;

  /// The logo artwork is made for light backgrounds, so in dark mode it sits on a cream plate.
  final bool plate;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      icon ? 'assets/brand/icon.png' : 'assets/brand/logo.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'RocksCart',
    );
    if (!plate || Theme.of(context).brightness == Brightness.light) return image;
    return Container(
      width: width,
      height: height,
      padding: EdgeInsets.all(icon ? 4 : 10),
      decoration: BoxDecoration(color: RcColors.light.background, borderRadius: BorderRadius.circular(icon ? 12 : 20)),
      child: Image.asset(icon ? 'assets/brand/icon.png' : 'assets/brand/logo.png', fit: BoxFit.contain, semanticLabel: 'RocksCart'),
    );
  }
}

/// White rounded card with the soft brand shadow.
class RcCard extends StatelessWidget {
  const RcCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.radius = 16, this.color, this.border, this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final BoxBorder? border;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final box = Container(
      decoration: BoxDecoration(color: color ?? c.card, borderRadius: BorderRadius.circular(radius), boxShadow: c.cardShadow, border: border),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return box;
    return GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: box);
  }
}

/// Square rounded icon tile used at the start of list rows.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.size = 40, this.background, this.color, this.round = false});
  final IconData icon;
  final double size;
  final Color? background, color;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background ?? c.secondary, borderRadius: BorderRadius.circular(round ? size : 12)),
      child: Icon(icon, size: size * 0.5, color: color ?? c.primary),
    );
  }
}

/// Small rounded label.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.icon, this.background, this.color, this.iconColor, this.size = 11});
  final String text;
  final IconData? icon;
  final Color? background, color, iconColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: background ?? c.leafSoft, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: size + 3, color: iconColor ?? color ?? c.primary), const SizedBox(width: 4)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(size, weight: FontWeight.w800, color: color ?? c.primary))),
      ]),
    );
  }
}

enum RcButtonKind { brand, leaf, sun, soft, outline, add, grey, danger }

enum RcButtonSize { xl, md, sm, pill }

class RcButton extends StatelessWidget {
  const RcButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = RcButtonKind.brand,
    this.size = RcButtonSize.xl,
    this.icon,
    this.expand = false,
    this.child,
    this.width,
  });
  final String label;
  final VoidCallback? onPressed;
  final RcButtonKind kind;
  final RcButtonSize size;
  final IconData? icon;
  final bool expand;
  final double? width;

  /// Custom content instead of the icon + label row.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final (Color bg, Color fg, BoxBorder? border) = switch (kind) {
      RcButtonKind.brand => (c.primary, c.onPrimary, null),
      RcButtonKind.leaf => (c.leaf, c.onLeaf, null),
      RcButtonKind.sun => (c.sun, c.onSun, null),
      RcButtonKind.soft => (c.secondary, c.primary, null),
      RcButtonKind.outline => (c.surface, c.primary, Border.all(color: c.primary.withValues(alpha: 0.25))),
      RcButtonKind.add => (c.surface, c.leaf, Border.all(color: c.leaf)),
      RcButtonKind.grey => (c.greyed, c.mutedForeground, null),
      RcButtonKind.danger => (c.destructive, Colors.white, null),
    };
    final (double h, double radius, double font, double padX) = switch (size) {
      RcButtonSize.xl => (52.0, 16.0, 16.0, 24.0),
      RcButtonSize.md => (40.0, 12.0, 14.0, 16.0),
      RcButtonSize.sm => (34.0, 12.0, 12.0, 12.0),
      RcButtonSize.pill => (32.0, 8.0, 12.0, 12.0),
    };
    final enabled = onPressed != null;
    final text = kind == RcButtonKind.add ? label.toUpperCase() : label;
    final style = (kind == RcButtonKind.brand || kind == RcButtonKind.sun)
        ? display(font, weight: FontWeight.w700, color: fg)
        : sans(font, weight: kind == RcButtonKind.add ? FontWeight.w800 : FontWeight.w700, color: fg, spacing: kind == RcButtonKind.add ? 0.4 : null);
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Semantics(
        button: true,
        enabled: enabled,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            width: expand ? double.infinity : width,
            height: h,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(radius),
              border: border,
              boxShadow: kind == RcButtonKind.brand && size == RcButtonSize.xl ? c.floatShadow : null,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(radius),
              onTap: onPressed,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padX),
                child: child ??
                    Row(mainAxisSize: expand || width != null ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (icon != null) ...[Icon(icon, size: font + 4, color: fg), const SizedBox(width: 8)],
                      Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
                    ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round white button with an icon, used in headers.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({super.key, required this.icon, required this.label, required this.onTap, this.size = 40, this.dot = false, this.background, this.color});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  final bool dot;
  final Color? background, color;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: background ?? c.surface, shape: BoxShape.circle, boxShadow: background == null ? c.cardShadow : null),
          child: Stack(alignment: Alignment.center, children: [
            Icon(icon, size: size * 0.5, color: color ?? c.primary),
            if (dot)
              Positioned(
                right: size * 0.22,
                top: size * 0.22,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(color: c.sun, shape: BoxShape.circle, border: Border.all(color: c.surface, width: 1.5)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class RcBackButton extends StatelessWidget {
  const RcBackButton({super.key, this.fallback = '/home'});
  final String fallback;

  @override
  Widget build(BuildContext context) =>
      CircleIconButton(icon: Icons.arrow_back_rounded, label: 'Go back', onTap: () => context.back(fallback));
}

/// Screen header: back button, title, optional subtitle and actions.
class RcTopBar extends StatelessWidget {
  const RcTopBar({super.key, required this.title, this.subtitle, this.right = const [], this.back = true, this.fallback = '/home'});
  final String title;
  final String? subtitle;
  final List<Widget> right;
  final bool back;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(children: [
        if (back) ...[RcBackButton(fallback: fallback), const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(18, weight: FontWeight.w700, color: c.primary))),
            if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(12, color: c.mutedForeground)),
          ]),
        ),
        for (final w in right) ...[const SizedBox(width: 8), w],
      ]),
    );
  }
}

/// Standard screen wrapper: header, scrolling content, floating cart bar, and either
/// the bottom navigation or a screen-specific bottom bar.
class RcPage extends StatelessWidget {
  const RcPage({super.key, this.header, required this.body, this.nav = true, this.cartBar = true, this.bottomBar, this.safeTop = true, this.background});
  final Widget? header;
  final Widget body;
  final bool nav, cartBar, safeTop;
  final Widget? bottomBar;
  final Color? background;

  /// Space to leave at the end of scrolling content so the floating cart bar never hides it.
  static const double cartBarSpace = 92;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // On the website the header holds the menu and the cart.
    final web = WebLayout.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: background ?? c.background,
        body: SafeArea(
          top: safeTop,
          bottom: false,
          child: Column(children: [
            if (header != null) header!,
            Expanded(
              child: Stack(children: [
                Positioned.fill(child: body),
                if (cartBar && !web) const Positioned(left: 12, right: 12, bottom: 10, child: CartBar()),
              ]),
            ),
            if (bottomBar != null) RcBottomBar(child: bottomBar!),
            if (nav && !web) const RcBottomNav(),
          ]),
        ),
      ),
    );
  }
}

/// Fixed bar at the bottom of a screen holding its main action.
class RcBottomBar extends StatelessWidget {
  const RcBottomBar({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 12)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.border))),
      padding: padding.copyWith(bottom: padding.bottom + MediaQuery.paddingOf(context).bottom),
      child: child,
    );
  }
}

/// The Profile icon; while the profile is incomplete, with a ring and the percentage.
class ProfileProgress extends StatelessWidget {
  const ProfileProgress({super.key, required this.icon, this.inset = 0});
  final Widget icon;

  /// How far the ring sits outside the icon.
  final double inset;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final pct = context.select<Store, int>((s) => s.user?.completionPercent ?? 100);
    if (pct >= 100) return icon;
    return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      icon,
      Positioned(
        left: -inset,
        right: -inset,
        top: -inset,
        bottom: -inset,
        child: IgnorePointer(child: CircularProgressIndicator(value: pct / 100, strokeWidth: 2.5, color: c.leaf, backgroundColor: c.border)),
      ),
      Positioned(
        top: -6,
        right: -22,
        child: IgnorePointer(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(color: c.sun, borderRadius: BorderRadius.circular(99)),
            child: Text('$pct%', style: sans(10, weight: FontWeight.w800, color: c.onSun)),
          ),
        ),
      ),
    ]);
  }
}

class RcBottomNav extends StatelessWidget {
  const RcBottomNav({super.key});

  static const _items = [
    ('/home', 'Home', Icons.home_outlined, Icons.home_rounded),
    ('/categories', 'Categories', Icons.grid_view_outlined, Icons.grid_view_rounded),
    ('/deals', 'My Deals', Icons.local_offer_outlined, Icons.local_offer_rounded),
    ('/orders', 'Orders', Icons.inventory_2_outlined, Icons.inventory_2_rounded),
    ('/profile', 'Profile', Icons.person_outline_rounded, Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final path = Uri.parse(ModalRoute.of(context)?.settings.name ?? '/').path;
    final pct = context.select<Store, int>((s) => s.user?.completionPercent ?? 100);
    return Container(
      decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.border))),
      padding: EdgeInsets.only(left: 8, right: 8, bottom: MediaQuery.paddingOf(context).bottom),
      child: Row(children: [
        for (final (route, label, icon, activeIcon) in _items)
          Expanded(
            child: Builder(builder: (context) {
              final active = path == route || (route == '/categories' && path.startsWith('/category'));
              return Semantics(
                button: true,
                selected: active,
                label: route == '/profile' && pct < 100 ? '$label, $pct% complete' : label,
                excludeSemantics: true,
                child: InkWell(
                  onTap: () {
                    if (path != route) context.goTab(route);
                  },
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      height: 4,
                      width: 32,
                      decoration: BoxDecoration(
                        color: active ? c.leaf : Colors.transparent,
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(4)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (route == '/profile' && pct < 100)
                      ProfileProgress(
                        inset: 1,
                        icon: SizedBox(width: 23, height: 23, child: Icon(active ? activeIcon : icon, size: 16, color: active ? c.primary : c.mutedForeground)),
                      )
                    else
                      Icon(active ? activeIcon : icon, size: 23, color: active ? c.primary : c.mutedForeground),
                    const SizedBox(height: 3),
                    Text(label, maxLines: 1, style: sans(11, weight: FontWeight.w600, color: active ? c.primary : c.mutedForeground)),
                    const SizedBox(height: 8),
                  ]),
                ),
              );
            }),
          ),
      ]),
    );
  }
}

/// Floating "View cart" bar shown while the cart has items.
class CartBar extends StatelessWidget {
  const CartBar({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final bill = store.bill;
    if (bill.itemCount == 0) return const SizedBox.shrink();
    final lines = store.cartLines.take(3).toList();
    final addOn = store.addOnOrder;
    final sub = sans(11, color: c.onPrimary.withValues(alpha: 0.75));
    return Semantics(
      button: true,
      label: 'View cart, ${bill.itemCount} ${bill.itemCount == 1 ? 'item' : 'items'}, ${formatINR(bill.subtotal)}',
      child: GestureDetector(
        onTap: () => context.go('/cart'),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(16), boxShadow: c.floatShadow),
          child: Row(children: [
            SizedBox(
              width: 36.0 + (lines.length - 1) * 24,
              height: 36,
              child: Stack(children: [
                for (var i = 0; i < lines.length; i++)
                  Positioned(
                    left: i * 24.0,
                    child: Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.primary, width: 2)),
                      child: RcImage(lines[i].product.image, width: 32, height: 32, radius: 32, cacheWidth: 96),
                    ),
                  ),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('${bill.itemCount} ${bill.itemCount == 1 ? 'item' : 'items'} · ${formatINR(bill.subtotal)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w800, color: c.onPrimary)),
                if (addOn != null)
                  Text('Adding to order #${addOn.number} · no delivery fee', maxLines: 1, overflow: TextOverflow.ellipsis, style: sub)
                else if (bill.productSavings > 0)
                  Text('You save ${formatINR(bill.productSavings)}', maxLines: 1, style: sub),
              ]),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: c.sun, borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.shopping_bag_outlined, size: 16, color: c.onSun),
                const SizedBox(width: 4),
                Text('View cart', style: sans(14, weight: FontWeight.w800, color: c.onSun)),
                Icon(Icons.chevron_right_rounded, size: 18, color: c.onSun),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.subtitle, this.icon, this.iconColor, this.actionLabel, this.onAction, this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 12)});
  final String title;
  final String? subtitle, actionLabel;
  final IconData? icon;
  final Color? iconColor;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Padding(
      padding: padding,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (icon != null) ...[Icon(icon, size: 20, color: iconColor ?? c.leaf), const SizedBox(width: 8)],
              Flexible(child: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(18, color: c.primary)))),
            ]),
            if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(12, color: c.mutedForeground)),
          ]),
        ),
        if (actionLabel != null)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.only(left: 12, top: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(actionLabel!, style: sans(14, weight: FontWeight.w700, color: c.leaf)),
                Icon(Icons.chevron_right_rounded, size: 18, color: c.leaf),
              ]),
            ),
          ),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action});
  final IconData icon;
  final String title, text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconTile(icon, size: 96, round: true),
          const SizedBox(height: 20),
          Text(title, textAlign: TextAlign.center, style: display(18, color: c.primary)),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.center, style: sans(14, color: c.mutedForeground)),
          if (action != null) ...[const SizedBox(height: 24), action!],
        ]),
      ),
    );
  }
}

/// Small uppercase heading above a group of rows.
class GroupTitle extends StatelessWidget {
  const GroupTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(text.toUpperCase(), style: sans(12, weight: FontWeight.w800, color: context.rc.mutedForeground, spacing: 1.4)),
      );
}

/// Card whose rows are separated by thin lines.
class RowsCard extends StatelessWidget {
  const RowsCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return RcCard(
      padding: EdgeInsets.zero,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: c.border),
          children[i],
        ],
      ]),
    );
  }
}

/// Row with an icon tile, a title, a description and something on the right.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.icon, required this.title, this.text, this.trailing, this.onTap, this.danger = false, this.padding = const EdgeInsets.all(16)});
  final IconData icon;
  final String title;
  final String? text;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final row = Padding(
      padding: padding,
      child: Row(children: [
        IconTile(icon, background: danger ? c.destructive.withValues(alpha: 0.1) : null, color: danger ? c.destructive : null),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w700, color: danger ? c.destructive : c.foreground)),
            if (text != null) Text(text!, maxLines: 2, overflow: TextOverflow.ellipsis, style: sans(12, color: c.mutedForeground)),
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ]),
    );
    if (onTap == null) return row;
    return Material(color: Colors.transparent, child: InkWell(onTap: onTap, child: row));
  }
}

/// Outlined text box used in forms and sheets.
class RcTextField extends StatelessWidget {
  const RcTextField({
    super.key,
    required this.controller,
    this.hint,
    this.label,
    this.error,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.capitalization = TextCapitalization.none,
    this.style,
  });
  final TextEditingController controller;
  final String? hint, label, error;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged, onSubmitted;
  final bool autofocus;
  final TextCapitalization capitalization;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    OutlineInputBorder border(Color color) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color, width: 2));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (label != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(label!, style: sans(12, weight: FontWeight.w700, color: c.mutedForeground))),
      TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        textCapitalization: capitalization,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: style ?? sans(14, weight: FontWeight.w600, color: c.foreground),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          hintStyle: sans(14, color: c.mutedForeground),
          filled: true,
          fillColor: c.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          enabledBorder: border(error != null ? c.destructive : c.input),
          focusedBorder: border(error != null ? c.destructive : c.leaf),
        ),
      ),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(error!, style: sans(11, weight: FontWeight.w600, color: c.destructive))),
    ]);
  }
}

/// Two-option switcher (tabs inside a soft track).
class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({super.key, required this.labels, required this.index, required this.onChanged});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.muted, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == index,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: i == index ? c.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: i == index ? c.cardShadow : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w700, color: i == index ? c.primary : c.mutedForeground)),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Round radio mark used for address and payment choices.
class RadioDot extends StatelessWidget {
  const RadioDot({super.key, required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? c.leaf : c.input, width: 2)),
      alignment: Alignment.center,
      child: selected ? Container(width: 10, height: 10, decoration: BoxDecoration(color: c.leaf, shape: BoxShape.circle)) : null,
    );
  }
}

/// Dashed outline around a rounded box.
class DashedBorder extends StatelessWidget {
  const DashedBorder({super.key, required this.child, required this.color, this.radius = 16, this.width = 2});
  final Widget child;
  final Color color;
  final double radius, width;

  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: _DashedPainter(color, radius, width), child: child);
}

class _DashedPainter extends CustomPainter {
  _DashedPainter(this.color, this.radius, this.width);
  final Color color;
  final double radius, width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(width / 2), Radius.circular(radius)));
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPainter old) => old.color != color || old.radius != radius || old.width != width;
}

/// Standard bottom sheet with a title and description, sized to its content and lifted above the keyboard.
Future<T?> showRcSheet<T>(BuildContext context, {required String title, String? description, Widget? leading, required Widget Function(BuildContext) builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final c = sheetContext.rc;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: c.input, borderRadius: BorderRadius.circular(8)))),
            const SizedBox(height: 16),
            Row(children: [
              if (leading != null) ...[leading, const SizedBox(width: 12)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(17, weight: FontWeight.w700, color: c.primary)),
                  if (description != null) Text(description, style: sans(13, color: c.mutedForeground)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            builder(sheetContext),
          ]),
        ),
      );
    },
  );
}

/// Yes/no question in a dialog; returns true when the destructive action is confirmed.
Future<bool> confirmDialog(BuildContext context, {required String title, required String text, required String confirm, String cancel = 'Cancel'}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final c = dialogContext.rc;
      return AlertDialog(
        title: Text(title, style: display(18, weight: FontWeight.w700, color: c.foreground)),
        content: Text(text, style: sans(14, color: c.mutedForeground)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(cancel, style: sans(14, weight: FontWeight.w700, color: c.primary))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: c.destructive, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirm, style: sans(14, weight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
