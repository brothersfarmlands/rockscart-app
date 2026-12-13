import 'package:flutter/material.dart';

import '../theme.dart';

/// Widest a shopping page (home, categories, lists of products) grows on a big screen.
const double kWideMaxWidth = 1200;

/// Widest a single-column page (login, cart, checkout, product, profile…) grows.
const double kNarrowMaxWidth = 680;

/// Keeps a screen at a comfortable width on tablets and laptops: the page sits in the middle
/// and everything inside it lays out as if the screen were that wide.
class ResponsivePage extends StatelessWidget {
  const ResponsivePage({super.key, required this.maxWidth, required this.child});
  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= maxWidth) return child;
    final c = context.rc;
    return ColoredBox(
      color: Color.alphaBlend(c.muted.withValues(alpha: 0.6), c.background),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.background,
            boxShadow: [BoxShadow(color: c.shadow.withValues(alpha: 0.08), blurRadius: 24)],
          ),
          child: SizedBox(
            width: maxWidth,
            child: MediaQuery(data: mq.copyWith(size: Size(maxWidth, mq.size.height)), child: child),
          ),
        ),
      ),
    );
  }
}

/// Product grid columns for a given width: 2 on phones, up to 6 on laptops.
int productColumns(double width) => (width / 190).floor().clamp(2, 6);
