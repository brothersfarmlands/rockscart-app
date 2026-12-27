import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Expandable rows (FAQs and legal text) inside one card.
class AccordionCard extends StatelessWidget {
  const AccordionCard({super.key, required this.items});
  final List<({String title, IconData? icon, List<String> paragraphs})> items;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return RowsCard(children: [
      for (final item in items)
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          // Its own see-through Material, so the tap ripple draws above the card's colour.
          child: Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 16),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              expandedAlignment: Alignment.centerLeft,
              iconColor: c.mutedForeground,
              collapsedIconColor: c.mutedForeground,
              leading: item.icon == null ? null : Icon(item.icon, size: 18, color: c.leaf),
              title: Text(item.title, style: sans(14, weight: FontWeight.w700, color: c.foreground)),
              children: [
                for (final p in item.paragraphs)
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(p, style: sans(12, color: c.mutedForeground, height: 1.55))),
              ],
            ),
          ),
        ),
    ]);
  }
}

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  final Map<String, bool> _settings = {'personalised': true, 'location': true, 'analytics': false};

  static const _toggles = [
    ('personalised', 'Personalised recommendations', 'Use my order history to suggest products', Icons.visibility_outlined),
    ('location', 'Location access', 'Detect my delivery area automatically', Icons.pin_drop_outlined),
    ('analytics', 'Share usage analytics', 'Help us improve the app anonymously', Icons.manage_accounts_outlined),
  ];

  /// The mobile number is how the customer signs in, so support changes it after checking who is asking.
  void _changePhone() {
    final support = shopConfig.supportPhone ?? shopConfig.supportEmail;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final c = dialogContext.rc;
        return AlertDialog(
          title: Text('Change mobile number', style: display(18, weight: FontWeight.w700, color: c.primary)),
          content: Text(
            'Your mobile number is how you sign in, so our support team changes it for you after a quick check.'
            '${support == null ? ' Use Help & Support to reach us.' : ' Contact us at $support.'}',
            style: sans(14, color: c.mutedForeground),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                context.go('/help');
              },
              child: const Text('Help & Support'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final user = store.user;
    final chevron = Icon(Icons.chevron_right_rounded, size: 18, color: c.mutedForeground);
    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: 'Account Privacy', fallback: '/profile'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        const GroupTitle('Privacy settings'),
        RowsCard(children: [
          for (final (key, label, text, icon) in _toggles)
            MergeSemantics(
              child: InfoRow(
                icon: icon,
                title: label,
                text: text,
                onTap: () => setState(() => _settings[key] = !_settings[key]!),
                trailing: Switch(value: _settings[key]!, onChanged: (v) => setState(() => _settings[key] = v)),
              ),
            ),
        ]),
        const SizedBox(height: 20),
        const GroupTitle('Personal information'),
        RowsCard(children: [
          InfoRow(
            icon: Icons.manage_accounts_outlined,
            title: 'Manage personal information',
            text: user != null ? '${user.name} · ${user.email ?? ''}' : 'Not logged in',
            trailing: chevron,
            onTap: () => context.goTab('/profile'),
          ),
          Opacity(
            opacity: user == null ? 0.5 : 1,
            child: InfoRow(
              icon: Icons.phone_outlined,
              title: 'Change mobile number',
              text: user != null && user.phone.isNotEmpty ? '+91 ${user.phone}' : '—',
              trailing: chevron,
              onTap: user == null ? null : _changePhone,
            ),
          ),
        ]),
        const SizedBox(height: 20),
        const GroupTitle('Legal'),
        const AccordionCard(items: [
          (
            title: 'Privacy Policy',
            icon: Icons.verified_user_outlined,
            paragraphs: [
              'RocksCart collects only the information needed to deliver your orders: your name, mobile number, email, delivery addresses and order history. If we do not deliver to you yet, it also keeps the area you tell us, so that we can contact you when we do.',
              'We never sell your personal data. Payment details are processed by RBI-compliant partners and are never stored on our servers.',
              'You can delete your account and data at any time from this screen. Full policy: rockscart.com/privacy',
            ],
          ),
          (
            title: 'Terms & Conditions',
            icon: Icons.description_outlined,
            paragraphs: [
              'Prices and availability may change based on daily market rates. Fresh produce weights may vary by ±10%.',
              'Damaged or unsatisfactory items can be reported within 24 hours of delivery for a full refund.',
              'All orders are paid online in advance. To cancel an order, contact support; travelling and managing charges may be deducted from the refund.',
              'Coupons cannot be combined and are subject to minimum order values. Full terms: rockscart.com/terms',
            ],
          ),
        ]),
        const SizedBox(height: 20),
        RcCard(
          padding: EdgeInsets.zero,
          border: Border.all(color: c.destructive.withValues(alpha: 0.3)),
          child: InfoRow(
            icon: Icons.delete_outline_rounded,
            title: 'Delete account',
            text: 'Permanently remove your account and data',
            danger: true,
            onTap: () async {
              final ok = await confirmDialog(
                context,
                title: 'Delete your account?',
                text: 'Your name, mobile number, email and saved addresses are deleted from RocksCart and you are signed out. '
                    'We keep only the order amounts the law requires for tax records. This cannot be undone.',
                confirm: 'Delete',
                cancel: 'Keep account',
              );
              if (!ok || !context.mounted) return;
              try {
                await store.deleteAccount();
              } on ApiException catch (e) {
                toast(e.message);
                return;
              } catch (_) {
                toast('Could not delete your account. Please check your connection and try again.');
                return;
              }
              toast('Your account has been deleted.');
              if (!context.mounted) return;
              context.restartAt('/login');
            },
          ),
        ),
      ]),
    );
  }
}
