import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../pricing.dart';
import '../router.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'privacy_screen.dart' show AccordionCard;

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  /// Shows and copies the support contact set by the Super Admin.
  static Future<void> _copy(String? value, String what) async {
    if (value == null) {
      toast('$what for support is not set up yet. Please use Chat.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: value));
    toast('$what copied: $value');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final faqs = <({String title, IconData? icon, List<String> paragraphs})>[
      (title: 'How fast is delivery?', icon: null, paragraphs: ['Most orders arrive within 15 minutes from your nearest RocksCart store.']),
      (
        title: 'Is there a minimum order value?',
        icon: null,
        paragraphs: ['No minimum! Delivery is free on orders above ${formatINR(kFreeDeliveryMin)}; below that a ${formatINR(kDeliveryFee)} fee applies.'],
      ),
      (
        title: 'What if an item is damaged or not fresh?',
        icon: null,
        paragraphs: ["Report it within 24 hours from My Orders and we'll refund or replace it – no questions asked."],
      ),
      (
        title: 'Which payment methods are accepted?',
        icon: null,
        paragraphs: const ['All orders are paid online before delivery: UPI, debit or credit card. We do not take cash on delivery.'],
      ),
      (
        title: 'How do I cancel an order?',
        icon: null,
        paragraphs: const [
          'Please contact our support team by chat, phone or email. Orders cannot be cancelled in the app.',
          'Travelling and managing charges may be deducted from the refund. You see the refund amount and each deduction on the order page.',
        ],
      ),
      (
        title: 'Where do you deliver?',
        icon: null,
        paragraphs: const ['To the sectors and societies you can choose in the address form. We are adding new ones.'],
      ),
      if (shopConfig.deliveryTerms.isNotEmpty) (title: 'Delivery terms', icon: null, paragraphs: [shopConfig.deliveryTerms]),
      (
        title: 'Can I change my delivery address after ordering?',
        icon: null,
        paragraphs: ["Contact support right away and we'll try to update it before your order is packed."],
      ),
    ];
    Widget tile(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: RcCard(
            padding: const EdgeInsets.symmetric(vertical: 16),
            onTap: onTap,
            child: Column(children: [
              IconTile(icon, size: 44, round: true, background: c.leafSoft),
              const SizedBox(height: 8),
              Text(label, style: sans(12, weight: FontWeight.w700, color: c.foreground)),
            ]),
          ),
        );
    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: 'Help & Support', fallback: '/profile'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Row(children: [
          tile(Icons.chat_bubble_outline_rounded, 'Chat', () => context.go('/chat')),
          const SizedBox(width: 12),
          tile(Icons.phone_outlined, 'Call us', () => _copy(shopConfig.supportPhone, 'Phone number')),
          const SizedBox(width: 12),
          tile(Icons.mail_outline_rounded, 'Email', () => _copy(shopConfig.supportEmail, 'Email address')),
        ]),
        const SizedBox(height: 20),
        Text('Frequently asked questions', style: display(16, color: c.primary)),
        const SizedBox(height: 8),
        AccordionCard(items: faqs),
        if (shopConfig.supportHours.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Support is available ${shopConfig.supportHours}.', textAlign: TextAlign.center, style: sans(12, color: c.mutedForeground)),
        ],
      ]),
    );
  }
}
