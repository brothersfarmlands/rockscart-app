import 'package:flutter/material.dart';

import '../catalogue.dart';
import '../widgets/common.dart';
import '../widgets/responsive.dart';
import '../widgets/shop_widgets.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (WebLayout.of(context)) {
      // Website: the categories as a grid of large cards; the header already has search.
      return RcPage(
        header: const RcTopBar(title: 'Categories', subtitle: 'Everything fresh, in four aisles', back: false),
        body: LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= 1000 ? 2 : 1;
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 16, crossAxisSpacing: 16, mainAxisExtent: 200),
            itemCount: Catalogue.categories.length,
            itemBuilder: (_, i) => CategoryWideCard(category: Catalogue.categories[i], height: 200),
          );
        }),
      );
    }
    return RcPage(
      header: const RcTopBar(title: 'Categories', subtitle: 'Everything fresh, in four aisles', back: false),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, RcPage.cartBarSpace), children: [
        const SearchLink(),
        for (final category in Catalogue.categories) ...[const SizedBox(height: 16), CategoryWideCard(category: category)],
      ]),
    );
  }
}
