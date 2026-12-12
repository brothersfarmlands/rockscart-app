import 'package:flutter/material.dart';

import '../catalogue.dart';
import '../widgets/common.dart';
import '../widgets/shop_widgets.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RcPage(
      header: const RcTopBar(title: 'Categories', subtitle: 'Everything fresh, in four aisles', back: false),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, RcPage.cartBarSpace), children: [
        const SearchLink(),
        for (final category in Catalogue.categories) ...[const SizedBox(height: 16), CategoryWideCard(category: category)],
      ]),
    );
  }
}
