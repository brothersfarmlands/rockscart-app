import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../app.dart';
import '../pricing.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _link = 'https://shop.rockscart.com';

/// The first-order coupon running right now, if the shop has one.
Coupon? get _welcomeOffer => coupons.where((c) => c.firstOrderOnly).firstOrNull;

String get _message {
  final offer = _welcomeOffer;
  return 'I get my fresh veggies, fruits & dals from RocksCart! 🥬🍎 ${offer == null ? 'Try it here:' : 'Use code ${offer.code} for ${offer.title}:'}';
}

class ShareScreen extends StatelessWidget {
  const ShareScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final offer = _welcomeOffer;
    final steps = [
      (Icons.share_outlined, 'Share the link'),
      (Icons.shopping_basket_outlined, 'Friend fills a basket'),
      (Icons.card_giftcard_rounded, offer == null ? 'Fresh food at their door' : 'They use code ${offer.code}'),
    ];
    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: 'Share App', fallback: '/profile'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c.brandGradient),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(color: RcColors.light.background, borderRadius: BorderRadius.circular(16)),
              child: const RcLogo(width: 144, plate: false),
            ),
            const SizedBox(height: 20),
            Icon(Icons.card_giftcard_rounded, size: 40, color: Theme.of(context).brightness == Brightness.dark ? c.onPrimary : c.sun),
            const SizedBox(height: 8),
            Text(offer?.title ?? 'Share the freshness', textAlign: TextAlign.center, style: display(24, color: c.onPrimary)),
            const SizedBox(height: 4),
            Text(
              offer == null
                  ? 'Tell your friends and family about RocksCart.'
                  : 'Share the freshness! Your friends can use code ${offer.code} on their first order. ${offer.description}.',
              textAlign: TextAlign.center,
              style: sans(14, color: c.onPrimary.withValues(alpha: 0.85)),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        RcCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('RocksCart link', style: sans(12, weight: FontWeight.w700, color: c.mutedForeground)),
            const SizedBox(height: 8),
            DashedBorder(
              color: c.leaf.withValues(alpha: 0.5),
              radius: 12,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                decoration: BoxDecoration(color: c.leafSoft.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(child: Text(_link.replaceFirst('https://', ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: display(13, weight: FontWeight.w700, color: c.primary))),
                  const SizedBox(width: 8),
                  RcButton(
                    label: 'Copy',
                    icon: Icons.copy_rounded,
                    kind: RcButtonKind.leaf,
                    size: RcButtonSize.sm,
                    onPressed: () async {
                      await Clipboard.setData(const ClipboardData(text: _link));
                      toast('Link copied');
                    },
                  ),
                ]),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: RcCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(children: [
                    IconTile(steps[i].$1, round: true, background: c.sunSoft, color: c.foreground),
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '${i + 1}. ', style: sans(11, weight: FontWeight.w700, color: c.leaf)),
                        TextSpan(text: steps[i].$2),
                      ]),
                      textAlign: TextAlign.center,
                      style: sans(11, weight: FontWeight.w700, color: c.foreground, height: 1.25),
                    ),
                  ]),
                ),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 20),
        RcButton(
          label: 'Share App',
          icon: Icons.share_outlined,
          expand: true,
          onPressed: () async {
            try {
              await Share.share('$_message $_link', subject: 'RocksCart');
            } catch (_) {
              toast("Couldn't open sharing – copy the link instead");
            }
          },
        ),
      ]),
    );
  }
}
