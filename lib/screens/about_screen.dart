import 'package:flutter/material.dart';

import '../app.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _promises = [
  (Icons.spa_outlined, 'Farm to doorstep', 'Sourced directly from 500+ farmers across India.'),
  (Icons.eco_outlined, 'Quality checked', 'Every item passes a 3-step freshness check.'),
  (Icons.timer_outlined, 'Delivered in minutes', 'Neighbourhood stores for 15-minute delivery.'),
];

const _socials = [
  ('Instagram', Icons.camera_alt_outlined),
  ('Facebook', Icons.facebook_rounded),
  ('X', Icons.alternate_email_rounded),
  ('LinkedIn', Icons.business_center_outlined),
];

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    Widget contact(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 16, color: c.leaf),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: sans(14, color: c.foreground))),
          ]),
        );
    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: 'About Us', fallback: '/profile'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        RcCard(
          radius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(children: [
            const RcLogo(width: 192),
            const SizedBox(height: 16),
            Text(
              'RocksCart is a quick-commerce grocery brand on a mission to make fresh, honest food effortless for every Indian kitchen – '
              'from the morning sabzi run to the Sunday rajma-chawal.',
              textAlign: TextAlign.center,
              style: sans(14, color: c.mutedForeground, height: 1.55),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c.brandGradient),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('OUR MISSION', style: sans(11, weight: FontWeight.w800, color: Theme.of(context).brightness == Brightness.dark ? c.onPrimary : c.sun, spacing: 1.4)),
            const SizedBox(height: 8),
            Text(
              'To bring the freshness of the farm to your doorstep – fairly priced, responsibly sourced, and always on time.',
              style: display(17, weight: FontWeight.w700, color: c.onPrimary, height: 1.35),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        Text('Our freshness commitment', style: display(16, color: c.primary)),
        const SizedBox(height: 12),
        for (final (icon, title, text) in _promises)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RcCard(
              child: Row(children: [
                IconTile(icon, size: 44, background: c.leafSoft),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: sans(14, weight: FontWeight.w700, color: c.foreground)),
                    Text(text, style: sans(12, color: c.mutedForeground)),
                  ]),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        RcCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Contact us', style: display(16, color: c.primary)),
            contact(Icons.mail_outline_rounded, 'hello@rockscart.in'),
            contact(Icons.phone_outlined, '+91 1800 000 0000'),
            contact(Icons.place_outlined, 'RocksCart HQ, address to be announced'),
          ]),
        ),
        const SizedBox(height: 20),
        Text('FOLLOW US', textAlign: TextAlign.center, style: sans(12, weight: FontWeight.w700, color: c.mutedForeground, spacing: 1.4)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (label, icon) in _socials)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: CircleIconButton(icon: icon, label: label, size: 44, background: c.primary, color: c.onPrimary, onTap: () => toast('$label opens here (demo)')),
            ),
        ]),
      ]),
    );
  }
}
