import 'package:flutter/material.dart';

import '../catalogue.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/product_widgets.dart';
import '../widgets/shop_widgets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery = ''});
  final String initialQuery;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _query = TextEditingController(text: widget.initialQuery);

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _set(String v) {
    _query.value = TextEditingValue(text: v, selection: TextSelection.collapsed(offset: v.length));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final q = _query.text;
    final results = Catalogue.search(q);
    return RcPage(
      nav: false,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(children: [
          const RcBackButton(),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border), boxShadow: c.cardShadow),
              child: Row(children: [
                Icon(Icons.search_rounded, size: 21, color: c.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    label: 'Search products',
                    child: TextField(
                      controller: _query,
                      autofocus: widget.initialQuery.isEmpty,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      style: sans(14, weight: FontWeight.w600, color: c.foreground),
                      decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: kSearchPlaceholder, hintStyle: sans(14, color: c.mutedForeground)),
                    ),
                  ),
                ),
                if (q.isNotEmpty)
                  Semantics(
                    button: true,
                    label: 'Clear search',
                    child: GestureDetector(onTap: () => _set(''), child: Icon(Icons.close_rounded, size: 18, color: c.mutedForeground)),
                  ),
              ]),
            ),
          ),
        ]),
      ),
      body: q.trim().isEmpty
          ? ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, RcPage.cartBarSpace), children: [
              Row(children: [
                Icon(Icons.trending_up_rounded, size: 16, color: c.leaf),
                const SizedBox(width: 8),
                Text('Popular searches', style: display(14, color: c.primary)),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in Catalogue.popularSearches)
                  GestureDetector(
                    onTap: () => _set(s),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(99), border: Border.all(color: c.border)),
                      child: Text(s, style: sans(14, weight: FontWeight.w600, color: c.foreground)),
                    ),
                  ),
              ]),
              const SizedBox(height: 24),
              Text('Browse categories', style: display(14, color: c.primary)),
              const SizedBox(height: 12),
              LayoutBuilder(builder: (context, box) {
                final w = (box.maxWidth - 24) / 3;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final cat in Catalogue.categories) SizedBox(width: w, child: CategoryTile(category: cat)),
                ]);
              }),
            ])
          : results.isNotEmpty
              ? ListView(padding: const EdgeInsets.only(bottom: RcPage.cartBarSpace), children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '${results.length} result${results.length > 1 ? 's' : ''} for '),
                        TextSpan(text: '"$q"', style: sans(14, weight: FontWeight.w700, color: c.foreground)),
                      ]),
                      style: sans(14, color: c.mutedForeground),
                    ),
                  ),
                  ProductGrid(products: results),
                ])
              : ListView(padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 64), children: [
                  Icon(Icons.search_off_rounded, size: 56, color: c.mutedForeground),
                  const SizedBox(height: 16),
                  Text('No results for "$q"', textAlign: TextAlign.center, style: display(18, color: c.primary)),
                  const SizedBox(height: 4),
                  Text('We currently stock vegetables, fruits, pulses, oils and rice. Try "tomato", "dal" or "basmati".',
                      textAlign: TextAlign.center, style: sans(14, color: c.mutedForeground)),
                ]),
    );
  }
}
