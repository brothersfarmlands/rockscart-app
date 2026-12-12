import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

IconData _icon(String event) => switch (event) {
      'out_for_delivery' || 'order_assigned' => Icons.two_wheeler_rounded,
      'delivered' => Icons.inventory_2_outlined,
      'order_cancelled' => Icons.cancel_outlined,
      'order_placed' => Icons.receipt_long_outlined,
      _ => Icons.notifications_none_rounded,
    };

String _ago(DateTime at) {
  final d = DateTime.now().difference(at);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} ${d.inHours == 1 ? 'hr' : 'hrs'} ago';
  if (d.inDays == 1) return 'Yesterday';
  if (d.inDays < 7) return '${d.inDays} days ago';
  return DateFormat('d MMM').format(at);
}

/// The notification inbox opened from the bell on Home. Order updates open that order.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = context.read<Store>();
    await store.loadInbox();
    if (!mounted) return;
    setState(() => _loading = false);
    // Opening the inbox counts as reading it; the dots stay until the next visit.
    store.markInboxRead();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final items = store.inbox;
    return RcPage(
      nav: false,
      header: RcTopBar(
        title: 'Notifications',
        right: [CircleIconButton(icon: Icons.settings_outlined, label: 'Notification preferences', onTap: () => context.go('/notifications'))],
      ),
      body: _loading && items.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
              ? const EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications yet',
                  text: 'Order updates and offers will show up here.',
                )
              : RefreshIndicator(
                  onRefresh: store.loadInbox,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, RcPage.cartBarSpace),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _InboxCard(item: items[i]),
                  ),
                ),
    );
  }
}

class _InboxCard extends StatelessWidget {
  const _InboxCard({required this.item});
  final InboxItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final orderId = item.orderId;
    return RcCard(
      color: item.read ? c.card.withValues(alpha: 0.6) : c.card,
      onTap: orderId == null ? null : () => context.go('/track/$orderId'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTile(_icon(item.event)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w700, color: c.foreground))),
              if (!item.read) ...[const SizedBox(width: 8), Container(width: 8, height: 8, decoration: BoxDecoration(color: c.sun, shape: BoxShape.circle))],
            ]),
            Text(item.body, style: sans(12, color: c.mutedForeground)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(_ago(item.at), style: sans(11, weight: FontWeight.w600, color: c.mutedForeground)),
              if (item.sentOnWhatsapp) const Pill('Also sent on WhatsApp', icon: Icons.chat_bubble_outline_rounded),
            ]),
            if (orderId != null) ...[
              const SizedBox(height: 8),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text('View order details', style: sans(12, weight: FontWeight.w700, color: c.leaf)),
                Icon(Icons.chevron_right_rounded, size: 15, color: c.leaf),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}
