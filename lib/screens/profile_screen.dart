import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/phone_prompt.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final user = store.user;
    final initials = ((user?.name ?? '').trim().isEmpty ? 'Rocks Cart' : user!.name).split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join().toUpperCase();
    final stats = [
      ('Orders', store.orders.length, '/orders', Icons.inventory_2_outlined, true),
      ('Wishlist', store.wishlist.length, '/wishlist', Icons.favorite_border_rounded, false),
      ('Addresses', store.addresses.length, '/addresses', Icons.place_outlined, false),
    ];

    Widget item(IconData icon, String label, String route, {String? text, String? badge}) => InfoRow(
          icon: icon,
          title: label,
          text: text,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          onTap: () => context.go(route),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (badge != null) ...[Pill(badge, background: c.sun, color: c.onSun, size: 10), const SizedBox(width: 6)],
            Icon(Icons.chevron_right_rounded, size: 18, color: c.mutedForeground),
          ]),
        );

    Widget group(String? title, List<Widget> rows) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null) GroupTitle(title),
            RowsCard(children: rows),
          ]),
        );

    Widget themeButton(String label, IconData icon, ThemeMode mode) {
      final on = store.themeMode == mode;
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          onTap: () => store.setTheme(mode),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: on ? c.primary : Colors.transparent, borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 15, color: on ? c.onPrimary : c.foreground),
              const SizedBox(width: 6),
              Text(label, style: sans(12, weight: FontWeight.w700, color: on ? c.onPrimary : c.foreground)),
            ]),
          ),
        ),
      );
    }

    return RcPage(
      safeTop: false,
      body: ListView(padding: const EdgeInsets.only(bottom: RcPage.cartBarSpace), children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c.brandGradient)),
            padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 28, 16, 64),
            child: Row(children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: c.sun, shape: BoxShape.circle, border: Border.all(color: c.onPrimary.withValues(alpha: 0.25), width: 4)),
                alignment: Alignment.center,
                child: Text(initials, style: display(24, color: c.onSun)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user == null ? 'Guest user' : (user.name.isEmpty ? 'Add your name' : user.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: display(20, color: c.onPrimary)),
                  Text(user == null ? 'Log in to sync your orders' : user.phone.isNotEmpty ? '+91 ${user.phone}' : (user.email ?? ''), style: sans(14, color: c.onPrimary.withValues(alpha: 0.85))),
                  if (user?.email != null && user!.email!.isNotEmpty)
                    Text(user.email!, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(12, color: c.onPrimary.withValues(alpha: 0.7))),
                ]),
              ),
              const SizedBox(width: 8),
              if (user != null)
                CircleIconButton(
                  icon: Icons.edit_outlined,
                  label: 'Edit profile',
                  background: c.onPrimary.withValues(alpha: 0.15),
                  color: c.onPrimary,
                  onTap: () => _editProfile(context, store),
                )
              else
                RcButton(label: 'Log in', kind: RcButtonKind.sun, size: RcButtonSize.sm, onPressed: () => context.go('/login')),
            ]),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: -40,
            child: Row(children: [
              for (var i = 0; i < stats.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                  child: RcCard(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    onTap: () => stats[i].$5 ? context.goTab(stats[i].$3) : context.go(stats[i].$3),
                    child: Column(children: [
                      Icon(stats[i].$4, size: 20, color: c.leaf),
                      const SizedBox(height: 4),
                      Text('${stats[i].$2}', style: display(18, color: c.primary)),
                      Text(stats[i].$1, style: sans(11, weight: FontWeight.w600, color: c.mutedForeground)),
                    ]),
                  ),
                ),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 64),
        if (user != null && user.needsPhone) ...[const ProfileCompletionCard(), const SizedBox(height: 16)],
        group('Shopping', [
          InfoRow(
            icon: Icons.inventory_2_outlined,
            title: 'My Orders',
            text: 'Track, reorder & view history',
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            onTap: () => context.goTab('/orders'),
            trailing: Icon(Icons.chevron_right_rounded, size: 18, color: c.mutedForeground),
          ),
          item(Icons.favorite_border_rounded, 'My Wishlist', '/wishlist', text: '${store.wishlist.length} saved items'),
          item(Icons.place_outlined, 'Saved Addresses', '/addresses', text: '${store.addresses.length} addresses'),
          item(Icons.credit_card_rounded, 'Payment Settings', '/payments', text: '${store.payments.length} saved methods'),
        ]),
        group('Settings', [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              Expanded(child: Text('Appearance', style: sans(14, weight: FontWeight.w700, color: c.foreground))),
              Semantics(
                label: 'Appearance',
                container: true,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: c.muted, borderRadius: BorderRadius.circular(10)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    themeButton('Light', Icons.light_mode_outlined, ThemeMode.light),
                    const SizedBox(width: 4),
                    themeButton('Dark', Icons.dark_mode_outlined, ThemeMode.dark),
                  ]),
                ),
              ),
            ]),
          ),
          item(Icons.notifications_none_rounded, 'Notification Preferences', '/notifications'),
          item(Icons.verified_user_outlined, 'Account Privacy', '/privacy'),
        ]),
        group('More', [
          item(Icons.share_outlined, 'Share App', '/share', text: 'Invite friends, earn ₹100', badge: '₹100'),
          item(Icons.info_outline_rounded, 'About Us', '/about'),
          item(Icons.chat_bubble_outline_rounded, 'Chat with us', '/chat', text: 'Instant answers from our assistant'),
          item(Icons.help_outline_rounded, 'Help & Support', '/help'),
        ]),
        if (user != null)
          group(null, [
            InfoRow(
              icon: Icons.logout_rounded,
              title: 'Logout',
              danger: true,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              onTap: () async {
                await store.logout();
                toast("You've been logged out");
                if (context.mounted) context.restartAt('/login');
              },
            ),
          ]),
        Text('RocksCart v1.0.0 · Freshness at your doorstep', textAlign: TextAlign.center, style: sans(12, color: c.mutedForeground)),
        const SizedBox(height: 8),
      ]),
    );
  }

  void _editProfile(BuildContext context, Store store) {
    final name = TextEditingController(text: store.user?.name ?? '');
    final email = TextEditingController(text: store.user?.email ?? '');
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final c = dialogContext.rc;
        return AlertDialog(
          title: Text('Edit profile', style: display(18, weight: FontWeight.w700, color: c.primary)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Update how we greet you.', style: sans(14, color: c.mutedForeground)),
              const SizedBox(height: 16),
              RcTextField(controller: name, label: 'Full name', capitalization: TextCapitalization.words),
              const SizedBox(height: 12),
              RcTextField(controller: email, label: 'Email', keyboardType: TextInputType.emailAddress),
              const SizedBox(height: 16),
              RcButton(
                label: 'Save',
                expand: true,
                onPressed: () async {
                  if (name.text.trim().isEmpty) return;
                  try {
                    await store.updateUser(name: name.text.trim(), email: email.text.trim());
                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                    toast('Profile updated');
                  } on ApiException catch (e) {
                    toast(e.message);
                  }
                },
              ),
            ]),
          ),
        );
      },
    );
  }
}
