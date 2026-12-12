import 'package:flutter/material.dart';

import '../catalogue.dart';
import '../models.dart';
import '../router.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/product_widgets.dart';

enum _Sort { relevance, low, high, discount }

enum _Filter { all, offer, instock }

const _sortLabels = {
  _Sort.relevance: 'Relevance',
  _Sort.low: 'Price: Low to High',
  _Sort.high: 'Price: High to Low',
  _Sort.discount: 'Discount',
};

const _filterLabels = {_Filter.all: 'All', _Filter.offer: 'On offer', _Filter.instock: 'In stock'};

/// Category screen: category chips, a side list of sub-categories and a two-column product grid.
class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key, required this.slug, this.initialSub});
  final String slug;
  final String? initialSub;

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  late String? _sub = widget.initialSub;
  _Sort _sort = _Sort.relevance;
  _Filter _filter = _Filter.all;
  final _grid = ScrollController();

  @override
  void dispose() {
    _grid.dispose();
    super.dispose();
  }

  List<Product> _list(String slug, String? subId) {
    var items = Catalogue.bySubcategory(slug, subId);
    if (_filter == _Filter.offer) items = items.where((p) => p.tags.contains('offer')).toList();
    if (_filter == _Filter.instock) items = items.where((p) => p.inStock).toList();
    int price(Product p) => p.defaultVariant.price;
    int off(Product p) => p.defaultVariant.discountPercent;
    if (_sort == _Sort.low) items = [...items]..sort((a, b) => price(a) - price(b));
    if (_sort == _Sort.high) items = [...items]..sort((a, b) => price(b) - price(a));
    if (_sort == _Sort.discount) items = [...items]..sort((a, b) => off(b) - off(a));
    return items;
  }

  void _selectSub(String? id) {
    setState(() => _sub = id);
    if (_grid.hasClients) _grid.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final category = Catalogue.category(widget.slug);
    if (category == null) return const NotFoundScreen();
    final subs = Catalogue.subcategoriesOf(category.slug);
    final activeSub = Catalogue.subcategory(category.slug, _sub);
    final total = Catalogue.bySubcategory(category.slug, activeSub?.id).length;
    final list = _list(category.slug, activeSub?.id);
    final bannerText = switch (category.tone) { 'brand' => RcColors.bannerOnBrand, 'sun' => c.onSun, _ => RcColors.bannerOnLight };
    final side = <({String? id, String name, String image})>[
      (id: null, name: 'All', image: category.image),
      for (final s in subs) (id: s.id, name: s.name, image: Catalogue.subcategoryImage(s)),
    ];

    return RcPage(
      header: Column(mainAxisSize: MainAxisSize.min, children: [
        RcTopBar(
          title: category.name,
          subtitle: '${activeSub != null ? '${activeSub.name} · ' : ''}$total products',
          fallback: '/categories',
          right: [CircleIconButton(icon: Icons.search_rounded, label: 'Search', onTap: () => context.go('/search'))],
        ),
        SizedBox(
          height: 50,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            itemCount: Catalogue.categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final cat = Catalogue.categories[i];
              final on = cat.slug == category.slug;
              return Semantics(
                button: true,
                selected: on,
                child: GestureDetector(
                  onTap: on ? null : () => context.replace('/category/${cat.slug}'),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                    decoration: BoxDecoration(
                      color: on ? c.primary : c.surface,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: on ? c.primary : c.border),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      RcImage(cat.image, width: 28, height: 28, radius: 28, cacheWidth: 90),
                      const SizedBox(width: 8),
                      Text(cat.name, style: sans(14, weight: FontWeight.w700, color: on ? c.onPrimary : c.foreground)),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
        Divider(height: 1, thickness: 1, color: c.border),
      ]),
      body: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Side list of sub-categories.
        Container(
          width: 78,
          decoration: BoxDecoration(border: Border(right: BorderSide(color: c.border))),
          child: Semantics(
            label: 'Sub-categories',
            container: true,
            child: ListView(padding: const EdgeInsets.only(bottom: RcPage.cartBarSpace), children: [
              for (final s in side)
                Builder(builder: (context) {
                  final on = s.id == activeSub?.id;
                  return Semantics(
                    button: true,
                    selected: on,
                    label: s.name,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _selectSub(s.id),
                      child: Container(
                        color: on ? c.leafSoft : Colors.transparent,
                        child: Stack(children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                            child: Column(children: [
                              Container(
                                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? c.primary : Colors.transparent, width: 2)),
                                child: RcImage(s.image, width: 46, height: 46, radius: 46, cacheWidth: 150),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                width: double.infinity,
                                child: Text(s.name,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: sans(11, weight: on ? FontWeight.w800 : FontWeight.w600, color: on ? c.primary : c.mutedForeground, height: 1.2)),
                              ),
                            ]),
                          ),
                          if (on)
                            Positioned(
                              right: 0,
                              top: 8,
                              bottom: 8,
                              child: Container(width: 4, decoration: BoxDecoration(color: c.primary, borderRadius: const BorderRadius.horizontal(left: Radius.circular(4)))),
                            ),
                        ]),
                      ),
                    ),
                  );
                }),
            ]),
          ),
        ),
        // Banner, filters and products.
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => CustomScrollView(controller: _grid, slivers: [
              SliverToBoxAdapter(
                child: Container(
                  height: 112,
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  decoration: BoxDecoration(color: RcColors.light.primary, borderRadius: BorderRadius.circular(16)),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(children: [
                    Positioned.fill(child: RcImage(category.banner, alignment: Alignment.centerRight, cacheWidth: 900)),
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: 0.62,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('ROCKSCART FRESH', maxLines: 1, style: sans(10, weight: FontWeight.w800, color: bannerText.withValues(alpha: 0.8), spacing: 1.2)),
                            Text(activeSub?.name ?? category.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: display(17, color: bannerText, height: 1.15)),
                            Flexible(child: Text(category.tagline, maxLines: 2, overflow: TextOverflow.ellipsis, style: sans(11, color: bannerText.withValues(alpha: 0.85)))),
                          ]),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _FilterBar(
                  background: c.background,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(children: [
                            for (final f in _Filter.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Semantics(
                                  button: true,
                                  selected: _filter == f,
                                  child: GestureDetector(
                                    onTap: () => setState(() => _filter = f),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: _filter == f ? c.leafSoft : c.surface,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: _filter == f ? c.leaf : c.border),
                                      ),
                                      child: Text(_filterLabels[f]!, style: sans(12, weight: FontWeight.w700, color: _filter == f ? c.primary : c.mutedForeground)),
                                    ),
                                  ),
                                ),
                              ),
                          ]),
                        ),
                      ),
                      PopupMenuButton<_Sort>(
                        tooltip: 'Sort products',
                        initialValue: _sort,
                        onSelected: (v) => setState(() => _sort = v),
                        color: c.card,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        itemBuilder: (_) => [
                          for (final s in _Sort.values)
                            PopupMenuItem(value: s, child: Text(_sortLabels[s]!, style: sans(14, weight: s == _sort ? FontWeight.w800 : FontWeight.w600, color: c.foreground))),
                        ],
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.border)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.swap_vert_rounded, size: 16, color: c.primary),
                            Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: c.mutedForeground),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              if (list.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 64),
                    child: Text('No products match this filter.', textAlign: TextAlign.center, style: sans(14, color: c.mutedForeground)),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, RcPage.cartBarSpace),
                  sliver: SliverGrid(
                    gridDelegate: productGridDelegate(box.maxWidth - 24, rowSpacing: 20),
                    delegate: SliverChildBuilderDelegate((_, i) => ProductCard(key: ValueKey(list[i].id), product: list[i]), childCount: list.length),
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _FilterBar extends SliverPersistentHeaderDelegate {
  _FilterBar({required this.child, required this.background});
  final Widget child;
  final Color background;

  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => ColoredBox(color: background, child: Center(child: child));

  @override
  bool shouldRebuild(_FilterBar oldDelegate) => true;
}
