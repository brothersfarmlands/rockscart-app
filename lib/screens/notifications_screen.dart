import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _rows = [
  ('orders', 'Order updates', 'Packing, delivery and refund status', Icons.inventory_2_outlined),
  ('offers', 'Offers & discounts', 'Coupons and price drops on your favourites', Icons.confirmation_number_outlined),
  ('newProducts', 'New products', 'Seasonal arrivals and fresh launches', Icons.auto_awesome_outlined),
  ('promotions', 'Promotional notifications', 'Festive sales and campaigns', Icons.campaign_outlined),
  ('whatsapp', 'WhatsApp notifications', 'Get order updates and offers on WhatsApp', Icons.chat_bubble_outline_rounded),
];

/// Notification preferences (switches).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: 'Notifications', subtitle: 'Preferences', fallback: '/profile'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        RowsCard(children: [
          for (final (key, label, text, icon) in _rows)
            MergeSemantics(
              child: InfoRow(
                icon: icon,
                title: label,
                text: text,
                onTap: () => store.setPref(key, !store.pref(key)),
                trailing: Switch(value: store.pref(key), onChanged: (v) => store.setPref(key, v)),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('We recommend keeping order updates on so you never miss a delivery.', style: sans(12, color: c.mutedForeground, height: 1.5)),
        ),
      ]),
    );
  }
}
