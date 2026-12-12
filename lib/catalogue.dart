import 'api.dart';
import 'models.dart';
import 'pricing.dart';

/// The product catalogue, loaded from the API when the app starts
/// (`/v1/categories`, `/products`, `/banners`, `/config`, `/coupons`).
class Catalogue {
  Catalogue._();

  static List<Category> categories = const [];
  static List<Product> products = const [];
  static List<PromoBanner> banners = const [];
  static List<PromoBanner> dealBanners = const [];
  static List<String> popularSearches = const [];
  static List<Subcategory> subcategories = const [];
  static List<VarietyGroup> varietyGroups = const [];
  static Map<String, Product> _byId = const {};
  static Map<String, Product> _byUuid = const {};

  static bool get isLoaded => products.isNotEmpty;

  /// Fetches everything the shop screens need, in parallel.
  static Future<void> load(Api api) async {
    final r = await Future.wait([
      api.get('/categories'),
      api.get('/products', query: {'limit': '500'}),
      api.get('/banners', query: {'placement': 'home'}),
      api.get('/banners', query: {'placement': 'deals'}),
      api.get('/config'),
      api.get('/coupons'),
    ]);
    loadFromApi(
      categories: r[0] as List,
      products: ((r[1] as Map)['items'] as List),
      banners: r[2] as List,
      dealBanners: r[3] as List,
      config: (r[4] as Map).cast<String, dynamic>(),
      coupons: r[5] as List,
      media: api.media,
    );
  }

  /// Builds the catalogue from API responses (also used by the tests).
  static void loadFromApi({
    required List categories,
    required List products,
    required List banners,
    List dealBanners = const [],
    Map<String, dynamic> config = const {},
    List coupons = const [],
    MediaUrl? media,
  }) {
    final m = media ?? (String? u) => u ?? '';
    Map<String, dynamic> obj(Object? e) => (e as Map).cast<String, dynamic>();
    Catalogue.categories = categories.map((e) => Category.fromJson(obj(e), m)).toList();
    Catalogue.products = products.map((e) => Product.fromJson(obj(e), m)).where((p) => p.variants.isNotEmpty).toList();
    Catalogue.banners = banners.map((e) => PromoBanner.fromJson(obj(e), m)).toList();
    Catalogue.dealBanners = dealBanners.map((e) => PromoBanner.fromJson(obj(e), m)).toList();
    shopConfig = ShopConfig.fromJson(config);
    popularSearches = shopConfig.popularSearches;
    // Pricing reads coupons as a top-level list.
    setCoupons(coupons.map((e) => Coupon.fromJson(obj(e))).toList());
    _byId = {for (final p in Catalogue.products) p.id: p};
    _byUuid = {for (final p in Catalogue.products) p.uuid: p};

    // Sub-categories, in the order the API lists them, with the products that belong to each.
    subcategories = [
      for (final c in categories.map(obj))
        for (final s in ((c['subcategories'] as List?) ?? const []).map(obj))
          Subcategory(
            id: s['slug'] as String,
            name: s['name'] as String,
            category: c['slug'] as String,
            productIds: Catalogue.products.where((p) => p.category == c['slug'] && p.subcategory == s['slug']).map((p) => p.id).toList(),
          ),
    ];

    final groups = <String, List<String>>{};
    for (final p in Catalogue.products) {
      if (p.varietyGroup != null && p.varietyGroup!.isNotEmpty) (groups[p.varietyGroup!] ??= []).add(p.id);
    }
    varietyGroups = [for (final e in groups.entries) if (e.value.length > 1) VarietyGroup(name: e.key, productIds: e.value)];
  }

  static Product? product(String id) => _byId[id];
  static Product? productByUuid(String uuid) => _byUuid[uuid];

  /// Index of a pack inside today's product, or -1.
  static int variantIndex(String slug, String variantId) {
    final p = product(slug);
    if (p == null) return -1;
    return p.variants.indexWhere((v) => v.id == variantId);
  }

  static Category? category(String slug) {
    for (final c in categories) {
      if (c.slug == slug) return c;
    }
    return null;
  }

  static List<Product> byCategory(String slug) => products.where((p) => p.category == slug).toList();
  static List<Product> byTag(String tag) => products.where((p) => p.tags.contains(tag)).toList();

  // ---- Sub-categories -----------------------------------------------------

  static List<Subcategory> subcategoriesOf(String category) =>
      subcategories.where((s) => s.category == category && s.productIds.isNotEmpty).toList();

  static Subcategory? subcategory(String category, String? id) {
    for (final s in subcategories) {
      if (s.category == category && s.id == id) return s;
    }
    return null;
  }

  /// Products of one sub-category, or the whole category when none (or an unknown one) is given.
  static List<Product> bySubcategory(String category, [String? id]) {
    final sub = subcategory(category, id);
    if (sub == null) return byCategory(category);
    return sub.productIds.map(product).whereType<Product>().toList();
  }

  /// Picture for a sub-category's side-list entry: its first product's photo.
  static String subcategoryImage(Subcategory sub) {
    final first = sub.productIds.isEmpty ? null : product(sub.productIds.first);
    return first?.image ?? category(sub.category)?.image ?? '';
  }

  // ---- Other types of the same item ---------------------------------------

  /// The other types of the same item with the item's name; empty when there are none.
  static ({String name, List<Product> products}) varieties(String productId) {
    for (final g in varietyGroups) {
      if (g.productIds.contains(productId)) {
        return (name: g.name, products: g.productIds.where((id) => id != productId).map(product).whereType<Product>().toList());
      }
    }
    return (name: '', products: const <Product>[]);
  }

  // ---- Search -------------------------------------------------------------

  static String _normalize(String t) =>
      t.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Bilingual search: matches the English name, Hindi/local name or keywords – full,
  /// partial and case-insensitive. Every word typed must appear somewhere.
  static List<Product> search(String query) {
    final term = _normalize(query);
    if (term.isEmpty) return const [];
    final words = term.split(' ');
    final scored = <({Product p, int score, int order})>[];
    var order = 0;
    for (final p in products) {
      final fields = [p.name, p.localName, ...p.keywords].map(_normalize).toList();
      final hay = [...fields, p.category].join(' | ');
      if (!words.every(hay.contains)) continue;
      var score = 3;
      if (fields.any((f) => f == term)) {
        score = 0;
      } else if (fields.any((f) => f.startsWith(term) || f.contains(' $term'))) {
        score = 1;
      } else if (fields.any((f) => f.contains(term))) {
        score = 2;
      }
      scored.add((p: p, score: score, order: order++));
    }
    scored.sort((a, b) => a.score != b.score ? a.score - b.score : a.order - b.order);
    return scored.map((s) => s.p).toList();
  }
}
