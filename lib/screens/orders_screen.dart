import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../catalogue.dart';
import '../models.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/shop_widgets.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // Statuses change on the server (packed, out for delivery…), so fetch them each time.
    final store = context.read<Store>();
    WidgetsBinding.instance.addPostFrameCallback((_) => store.loadOrders());
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final orders = store.orders;
    final current = orders.where((o) => o.status.isActive).toList();
    final past = orders.where((o) => !o.status.isActive).toList();
    final list = _tab == 0 ? current : past;
    return RcPage(
      header: const RcTopBar(title: 'My Orders', back: false),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SegmentedTabs(labels: ['Current (${current.length})', 'Past (${past.length})'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        ),
        Expanded(
          child: store.ordersLoading
              ? const Center(child: CircularProgressIndicator())
              : list.isEmpty
              ? EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: _tab == 0 ? 'No active orders' : 'No past orders yet',
                  text: 'Your orders will show up here.',
                  action: RcButton(label: 'Shop now', onPressed: () => context.goTab('/home')),
                )
              : RefreshIndicator(
                  onRefresh: store.loadOrders,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, RcPage.cartBarSpace),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => _OrderCard(order: list[i]),
                  ),
                ),
        ),
      ]),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final active = order.status.isActive;
    final names = order.items.map((i) => i.name.isNotEmpty ? i.name : Catalogue.product(i.productId)?.name).whereType<String>().join(', ');
    final shown = order.items.take(4).toList();
    return RcCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('#${order.number}', style: display(14, color: c.primary)),
              Text(DateFormat('d MMM yyyy, h:mm a').format(order.date), style: sans(12, color: c.mutedForeground)),
            ]),
          ),
          const SizedBox(width: 8),
          OrderStatusBadge(status: order.status),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          SizedBox(
            width: 44.0 + (shown.length - 1) * 34,
            height: 44,
            child: Stack(children: [
              for (var i = 0; i < shown.length; i++)
                Positioned(
                  left: i * 34.0,
                  child: Container(
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: c.card, width: 2)),
                    child: RcImage(shown[i].image.isNotEmpty ? shown[i].image : Catalogue.product(shown[i].productId)?.image ?? '', width: 40, height: 40, radius: 10, cacheWidth: 130),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(names, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(12, color: c.mutedForeground))),
        ]),
        const SizedBox(height: 12),
        Divider(height: 1, color: c.border),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${order.itemCount} items · Total', style: sans(11, color: c.mutedForeground)),
              Text(formatINR(order.total), style: display(16, color: c.foreground)),
            ]),
          ),
          if (active) ...[
            RcButton(label: 'Track Order', icon: Icons.local_shipping_outlined, size: RcButtonSize.sm, onPressed: () => context.go('/track/${order.id}')),
            const SizedBox(width: 8),
          ],
          RcButton(
            label: 'Reorder',
            icon: Icons.replay_rounded,
            kind: active ? RcButtonKind.outline : RcButtonKind.leaf,
            size: RcButtonSize.sm,
            onPressed: () {
              context.read<Store>().reorder(order);
              toast('Items added to your cart', actionLabel: 'View', onAction: () => navigatorKey.currentState?.pushNamed('/cart'));
            },
          ),
        ]),
      ]),
    );
  }
}
