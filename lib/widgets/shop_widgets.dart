import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../catalogue.dart';
import '../models.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import 'area_picker.dart';
import 'common.dart';
import 'product_widgets.dart';

const String kSearchPlaceholder = 'Search vegetables, fruits, pulses, oils, rice...';

/// Search box look-alike that opens the search screen.
class SearchLink extends StatelessWidget {
  const SearchLink({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Semantics(
      button: true,
      label: 'Search products',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => context.go('/search'),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border), boxShadow: c.cardShadow),
          child: Row(children: [
            Icon(Icons.search_rounded, size: 21, color: c.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(kSearchPlaceholder, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, color: c.mutedForeground))),
            Icon(Icons.mic_none_rounded, size: 21, color: c.leaf),
          ]),
        ),
      ),
    );
  }
}

/// "FREE delivery on orders above ₹199" strip.
class FreeDeliveryStrip extends StatelessWidget {
  const FreeDeliveryStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: c.secondary, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(Icons.local_shipping_outlined, size: 24, color: c.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: 'FREE delivery', style: sans(14, weight: FontWeight.w800, color: c.primary)),
              TextSpan(text: ' on orders above ${formatINR(kFreeDeliveryMin)}'),
            ]),
            style: sans(14, color: c.primary),
          ),
        ),
      ]),
    );
  }
}

/// Category tabs with a product row for the chosen category underneath.
class CategoryTabs extends StatefulWidget {
  const CategoryTabs({super.key, this.limit = 10});
  final int limit;

  @override
  State<CategoryTabs> createState() => _CategoryTabsState();
}

class _CategoryTabsState extends State<CategoryTabs> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final categories = Catalogue.categories;
    if (categories.isEmpty) return const SizedBox.shrink();
    final current = categories[_index.clamp(0, categories.length - 1)];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth / 4).clamp(84.0, 200.0);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < categories.length; i++)
                Semantics(
                  button: true,
                  selected: i == _index,
                  label: categories[i].name,
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _index = i),
                    child: Container(
                      width: w,
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: i == _index ? c.primary : Colors.transparent, width: 2))),
                      child: Column(children: [
                        RcImage(categories[i].image, width: 56, height: 56, radius: 56, cacheWidth: 180),
                        const SizedBox(height: 6),
                        Text(categories[i].name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: sans(12, weight: i == _index ? FontWeight.w800 : FontWeight.w600, color: i == _index ? c.primary : c.mutedForeground, height: 1.2)),
                      ]),
                    ),
                  ),
                ),
            ]),
          );
        }),
      ),
      const SizedBox(height: 16),
      ProductRail(key: ValueKey(current.slug), products: Catalogue.byCategory(current.slug).take(widget.limit).toList()),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: GestureDetector(
          onTap: () => context.go('/category/${current.slug}'),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(color: c.secondary, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('See all ${current.name}', style: sans(14, weight: FontWeight.w800, color: c.primary)),
              const SizedBox(width: 4),
              Icon(Icons.arrow_forward_rounded, size: 16, color: c.primary),
            ]),
          ),
        ),
      ),
    ]);
  }
}

Color _toneBg(RcColors c, String tone) => switch (tone) { 'sun' => c.sunSoft, 'leaf' => c.leafSoft, _ => c.secondary };

/// Small square category tile (search screen).
class CategoryTile extends StatelessWidget {
  const CategoryTile({super.key, required this.category});
  final Category category;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return GestureDetector(
      onTap: () => context.go('/category/${category.slug}'),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
        decoration: BoxDecoration(color: _toneBg(c, category.tone), borderRadius: BorderRadius.circular(16)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AspectRatio(aspectRatio: 1, child: RcImage(category.image, radius: 12, cacheWidth: 300)),
          const SizedBox(height: 8),
          Text(category.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(13, weight: FontWeight.w700, color: c.primary)),
        ]),
      ),
    );
  }
}

/// Wide photo card for a category (categories screen).
class CategoryWideCard extends StatelessWidget {
  const CategoryWideCard({super.key, required this.category, this.height = 144});
  final Category category;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final text = switch (category.tone) { 'brand' => RcColors.bannerOnBrand, 'sun' => c.onSun, _ => RcColors.bannerOnLight };
    final count = Catalogue.byCategory(category.slug).length;
    return GestureDetector(
      onTap: () => context.go('/category/${category.slug}'),
      child: Container(
        height: height,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: c.cardShadow),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned.fill(child: RcImage(category.banner, alignment: Alignment.centerRight, cacheWidth: 1000)),
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: 0.6,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$count PRODUCTS', style: sans(11, weight: FontWeight.w700, color: text.withValues(alpha: 0.8), spacing: 1.2)),
                  Text(category.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(23, color: text)),
                  Flexible(child: Text(category.tagline, maxLines: 2, overflow: TextOverflow.ellipsis, style: sans(12, color: text.withValues(alpha: 0.85)))),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Explore', style: sans(12, weight: FontWeight.w700, color: RcColors.light.primary)),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 12, color: RcColors.light.primary),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class BillSummary extends StatelessWidget {
  const BillSummary({super.key, required this.bill, this.couponCode});
  final Bill bill;
  final String? couponCode;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    Widget row(String label, String value, {bool accent = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(child: Text(label, style: sans(14, color: c.mutedForeground))),
            const SizedBox(width: 8),
            Text(value, style: sans(14, weight: accent ? FontWeight.w700 : FontWeight.w600, color: accent ? c.leaf : c.foreground)),
          ]),
        );
    final saved = bill.productSavings + bill.discount;
    return RcCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Bill details', style: display(14, color: c.primary)),
        const SizedBox(height: 12),
        row('Item total (MRP)', formatINR(bill.mrpTotal)),
        if (bill.productSavings > 0) row('Product discount', '– ${formatINR(bill.productSavings)}', accent: true),
        row('Delivery charges', bill.delivery == 0 ? 'FREE' : formatINR(bill.delivery), accent: bill.delivery == 0),
        for (final x in bill.charges) row(x.name, formatINR(x.amount)),
        if (bill.discount > 0) row('Coupon ($couponCode)', '– ${formatINR(bill.discount)}', accent: true),
        CustomPaint(size: const Size(double.infinity, 1), painter: _HDash(c.border)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('To pay', style: display(15, color: c.primary)),
          Text(formatINR(bill.total), style: display(18, color: c.primary)),
        ]),
        if (saved > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: c.leafSoft, borderRadius: BorderRadius.circular(12)),
            child: Text("🎉 You're saving ${formatINR(saved)} on this order", textAlign: TextAlign.center, style: sans(12, weight: FontWeight.w700, color: c.primary)),
          ),
        ],
      ]),
    );
  }
}

class _HDash extends CustomPainter {
  _HDash(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_HDash old) => old.color != color;
}

/// Dashed divider line.
class DashedDivider extends StatelessWidget {
  const DashedDivider({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(double.infinity, 1), painter: _HDash(context.rc.border));
}

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final (IconData icon, Color bg, Color fg) = switch (status) {
      OrderStatus.placed => (Icons.schedule_rounded, c.sunSoft, c.foreground),
      OrderStatus.packed => (Icons.inventory_2_outlined, c.sunSoft, c.foreground),
      OrderStatus.outForDelivery => (Icons.local_shipping_outlined, c.leafSoft, c.primary),
      OrderStatus.delivered => (Icons.check_circle_outline_rounded, c.secondary, c.primary),
      OrderStatus.cancelled => (Icons.cancel_outlined, c.destructive.withValues(alpha: 0.1), c.destructive),
    };
    return Pill(status.label, icon: icon, background: bg, color: fg);
  }
}

class AddressCard extends StatelessWidget {
  const AddressCard({super.key, required this.address, this.selected = false, this.onSelect, this.onEdit, this.onDelete, this.onSetDefault});
  final Address address;
  final bool selected;
  final VoidCallback? onSelect, onEdit, onDelete, onSetDefault;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final icon = switch (address.label) { 'Home' => Icons.home_outlined, 'Work' => Icons.work_outline_rounded, _ => Icons.place_outlined };
    Widget chip(IconData i, String label, Color bg, Color fg, VoidCallback onTap) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(i, size: 14, color: fg),
              const SizedBox(width: 4),
              Text(label, style: sans(12, weight: FontWeight.w700, color: fg)),
            ]),
          ),
        );
    final hasActions = onEdit != null || onDelete != null || (onSetDefault != null && !address.isDefault);
    return Semantics(
      selected: onSelect == null ? null : selected,
      button: onSelect != null,
      child: RcCard(
        onTap: onSelect,
        border: Border.all(color: selected ? c.leaf : Colors.transparent, width: 2),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(address.label, style: display(14, color: c.primary)),
                  if (address.isDefault) ...[const SizedBox(width: 8), const Pill('DEFAULT', size: 10)],
                ]),
                const SizedBox(height: 4),
                Text('${address.name} · ${address.mobile}', style: sans(14, weight: FontWeight.w600, color: c.foreground)),
                const SizedBox(height: 2),
                Text(address.formatted, style: sans(12, color: c.mutedForeground, height: 1.5)),
                if (!address.canDeliver) ...[
                  const SizedBox(height: 4),
                  Text(address.societyId == null ? 'Choose your sector and society to deliver here' : "We don't deliver here right now",
                      style: sans(12, weight: FontWeight.w700, color: c.destructive)),
                ],
              ]),
            ),
            if (onSelect != null) Padding(padding: const EdgeInsets.only(top: 4, left: 8), child: RadioDot(selected: selected)),
          ]),
          if (hasActions) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: c.border),
            const SizedBox(height: 12),
            Row(children: [
              if (onEdit != null) chip(Icons.edit_outlined, 'Edit', c.secondary, c.primary, onEdit!),
              if (onEdit != null && onDelete != null) const SizedBox(width: 8),
              if (onDelete != null) chip(Icons.delete_outline_rounded, 'Delete', c.destructive.withValues(alpha: 0.1), c.destructive, onDelete!),
              const Spacer(),
              if (onSetDefault != null && !address.isDefault)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onSetDefault,
                  child: Padding(padding: const EdgeInsets.all(4), child: Text('Set as default', style: sans(12, weight: FontWeight.w700, color: c.leaf))),
                ),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// Bottom sheet to add a new address or edit [address].
Future<void> showAddressForm(BuildContext context, {Address? address}) {
  return showRcSheet<void>(
    context,
    title: address == null ? 'Add new address' : 'Edit address',
    description: 'Where should we deliver your groceries?',
    builder: (_) => _AddressForm(address: address),
  );
}

class _AddressForm extends StatefulWidget {
  const _AddressForm({this.address});
  final Address? address;

  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  static const _fields = [
    ('name', 'Full name', 'e.g. Priya Sharma'),
    ('mobile', 'Mobile number', '10-digit number'),
    ('house', 'House / Flat no.', 'e.g. Tower B, 204'),
    ('landmark', 'Landmark (optional)', 'e.g. Near Gate 2'),
  ];

  late final Map<String, TextEditingController> _c;
  late String _label;
  late bool _isDefault;
  String? _societyId;
  Map<String, String> _errors = {};
  bool _saving = false;

  /// API field name → form field.
  static const _apiFields = {'recipientName': 'name', 'phone': 'mobile', 'societyId': 'area'};

  @override
  void initState() {
    super.initState();
    final a = widget.address;
    // The area chosen after signing in is filled in, also on an address saved before we asked for it.
    _societyId = a?.societyId ?? context.read<Store>().societyId;
    _label = a?.label ?? 'Home';
    _isDefault = a?.isDefault ?? false;
    _c = {
      'name': TextEditingController(text: a?.name ?? ''),
      'mobile': TextEditingController(text: a?.mobile ?? ''),
      'house': TextEditingController(text: a?.house ?? ''),
      'landmark': TextEditingController(text: a?.landmark ?? ''),
    };
  }

  @override
  void dispose() {
    for (final controller in _c.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _v(String key) => _c[key]!.text.trim();

  Future<void> _submit() async {
    if (_saving) return;
    final e = <String, String>{};
    if (_v('name').isEmpty) e['name'] = 'Enter a name';
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(_v('mobile').replaceAll(RegExp(r'\D'), ''))) e['mobile'] = 'Enter a valid 10-digit mobile number';
    if (_v('house').isEmpty) e['house'] = 'Required';
    final store = context.read<Store>();
    final area = findArea(store.areas, _societyId);
    if (area == null) e['area'] = 'Choose your sector and society';
    setState(() => _errors = e);
    if (e.isNotEmpty || area == null) return;
    setState(() => _saving = true);
    try {
      final saved = await store.saveAddress(Address(
        id: widget.address?.id ?? '',
        label: _label,
        name: _v('name'),
        mobile: _v('mobile'),
        house: _v('house'),
        street: '${area.society.name}, ${area.sector.name}',
        landmark: _v('landmark'),
        city: '',
        state: '',
        pincode: '',
        isDefault: _isDefault,
        societyId: area.society.id,
      ));
      // A newly added address is the one the customer wants to deliver to.
      if (widget.address == null) store.selectAddress(saved.id);
      if (!mounted) return;
      Navigator.pop(context);
      toast(widget.address == null ? 'Address added' : 'Address updated');
    } on ApiException catch (err) {
      if (!mounted) return;
      final fieldErrors = <String, String>{};
      if (err.details is List) {
        for (final d in (err.details as List).whereType<Map>()) {
          final f = '${d['field']}';
          fieldErrors[_apiFields[f] ?? f] = 'Please check this';
        }
      }
      setState(() {
        _saving = false;
        _errors = fieldErrors;
      });
      toast(err.message);
    }
  }

  Widget _field((String, String, String) f) {
    final (key, label, hint) = f;
    return RcTextField(
      controller: _c[key]!,
      label: label,
      hint: hint,
      error: _errors[key],
      keyboardType: key == 'mobile' ? TextInputType.phone : TextInputType.text,
      capitalization: key == 'mobile' ? TextCapitalization.none : TextCapitalization.words,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('Save as', style: sans(12, weight: FontWeight.w700, color: c.mutedForeground)),
      const SizedBox(height: 8),
      Row(children: [
        for (final l in const ['Home', 'Work', 'Other'])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              button: true,
              selected: _label == l,
              child: GestureDetector(
                onTap: () => setState(() => _label = l),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(
                    color: _label == l ? c.leafSoft : c.surface,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: _label == l ? c.leaf : c.border),
                  ),
                  child: Text(l, style: sans(14, weight: FontWeight.w700, color: _label == l ? c.primary : c.mutedForeground)),
                ),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 16),
      AreaFields(societyId: _societyId, error: _errors['area'], onChanged: (id) => setState(() => _societyId = id)),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () {
            Navigator.pop(context);
            navigatorKey.currentState?.pushNamed('/area?listed=no');
          },
          child: const Text('My sector or society is not on the list'),
        ),
      ),
      for (final f in _fields) ...[_field(f), const SizedBox(height: 12)],
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _isDefault = !_isDefault),
        child: Row(children: [
          Checkbox(value: _isDefault, onChanged: (v) => setState(() => _isDefault = v ?? false)),
          Text('Set as default address', style: sans(14, weight: FontWeight.w600, color: c.foreground)),
        ]),
      ),
      const SizedBox(height: 12),
      RcButton(label: _saving ? 'Saving…' : 'Save address', expand: true, onPressed: _saving ? null : _submit),
    ]);
  }
}

String formatTimeLeft(Duration d) {
  final s = (d.inMilliseconds / 1000).ceil();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Rebuilds its child every second (for countdowns).
class EverySecond extends StatefulWidget {
  const EverySecond({super.key, required this.builder});
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<EverySecond> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}

/// "Forgot to add something?" offer shown on a just-placed order while its add-items window is open.
class AddItemsCard extends StatelessWidget {
  const AddItemsCard({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    return EverySecond(builder: (context, now) {
      if (!canAddItems(order, now)) return const SizedBox.shrink();
      final c = context.rc;
      return DashedBorder(
        color: c.leaf.withValues(alpha: 0.5),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: c.leafSoft, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconTile(Icons.shopping_basket_outlined, size: 44, round: true, background: c.surface),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Forgot to add something?', style: display(16, color: c.primary)),
                  Text('Add items now at no extra fee.', style: sans(14, color: c.foreground)),
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(Icons.timer_outlined, size: 14, color: c.primary),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text('${formatTimeLeft(addItemsTimeLeft(order, now))} left of $kAddItemsWindowMinutes minutes',
                          style: sans(12, weight: FontWeight.w700, color: c.primary)),
                    ),
                  ]),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            RcButton(
              label: 'Add items',
              size: RcButtonSize.md,
              expand: true,
              onPressed: () {
                context.read<Store>().startAddItems(order.id);
                toast('Add what you forgot – no extra delivery fee');
                context.restartAt('/home');
              },
            ),
          ]),
        ),
      );
    });
  }
}

/// Strip shown on cart and checkout while the cart is being added to an earlier order.
class AddingToOrderNotice extends StatelessWidget {
  const AddingToOrderNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final orderId = store.addToOrderId;
    if (orderId == null) return const SizedBox.shrink();
    return EverySecond(builder: (context, now) {
      final order = store.order(orderId);
      if (order == null || !canAddItems(order, now)) {
        // The window has ended: leave add-on mode after this frame and tell the customer.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (store.addToOrderId == orderId) {
            store.stopAddItems();
            toast('The $kAddItemsWindowMinutes-minute window to add items has ended');
          }
        });
        return const SizedBox.shrink();
      }
      final c = context.rc;
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: c.leafSoft, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(Icons.shopping_basket_outlined, size: 20, color: c.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Adding to order #${order.number}', maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w800, color: c.primary)),
              Text('No extra delivery fee · ${formatTimeLeft(addItemsTimeLeft(order, now))} left', style: sans(12, color: c.primary)),
            ]),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: store.stopAddItems,
            child: Padding(padding: const EdgeInsets.all(6), child: Text('Cancel', style: sans(12, weight: FontWeight.w700, color: c.destructive))),
          ),
        ]),
      );
    });
  }
}
