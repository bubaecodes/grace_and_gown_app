import 'package:grace_and_gown_app/core/network/api_client.dart';
import 'package:grace_and_gown_app/core/network/endpoints.dart';
import 'package:grace_and_gown_app/features/category/data/gown_categories.dart';
import 'package:grace_and_gown_app/features/shop/products/models/products.dart';

/// One page of `/products` results, plus the server's total count.
class ProductPage {
  const ProductPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  factory ProductPage.fromJson(Map<String, dynamic> json) => ProductPage(
        items: (json['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Product.fromJson)
            .toList(),
        page: (json['page'] as num?)?.toInt() ?? 1,
        limit: (json['limit'] as num?)?.toInt() ?? 20,
        total: (json['total'] as num?)?.toInt() ?? 0,
      );

  final List<Product> items;
  final int page;
  final int limit;
  final int total;
}

/// The catalogue endpoints from `api-reference.md`. The only place that
/// knows about `/products`, `/products/{id}` and `/categories`.
///
/// Controllers call these methods; HTTP, query-string keys and envelope
/// parsing stay inside [ApiClient] / [ProductPage].
class ProductRepository {
  ProductRepository._();

  static final ProductRepository instance = ProductRepository._();

  final ApiClient _api = ApiClient();

  /// `GET /products`. All query params are optional; [limit] is capped at
  /// 50 by the server.
  Future<ProductPage> fetchProducts({
    String? search,
    String? category,
    String? sort,
    int page = 1,
    int limit = 50,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'limit': '$limit',
      if (search != null && search.isNotEmpty) 'search': search,
      if (category != null && category.isNotEmpty) 'category': category,
      if (sort != null && sort.isNotEmpty) 'sort': sort,
    };
    return ProductPage.fromJson(
      await _api.get(Endpoints.products, query: query),
    );
  }

  /// Fetches every matching page (74 live products = two 50-item requests).
  /// The hard cap stops a misbehaving server from looping forever.
  Future<List<Product>> fetchAllProducts({
    String? search,
    String? category,
    String? sort,
  }) async {
    const maxPages = 10;
    final products = <Product>[];
    for (var page = 1; page <= maxPages; page++) {
      final result = await fetchProducts(
        search: search,
        category: category,
        sort: sort,
        page: page,
      );
      products.addAll(result.items);
      if (result.items.isEmpty || products.length >= result.total) break;
    }
    return products;
  }

  /// `GET /products/{id}` — single product, 404 for an unknown id.
  Future<Product> fetchProduct(int id) async =>
      Product.fromJson(await _api.get(Endpoints.product(id)));

  /// `GET /categories` — five categories with live counts and covers.
  /// The endpoint answers with a bare JSON array, hence `getList`.
  Future<List<GownCategory>> fetchCategories() async {
    final list = await _api.getList(Endpoints.categories);
    return list
        .whereType<Map<String, dynamic>>()
        .map(GownCategory.fromJson)
        .toList();
  }

}
