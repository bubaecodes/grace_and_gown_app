import 'dart:convert';

import 'package:grace_and_gown_app/features/category/data/gown_categories.dart';
import 'package:grace_and_gown_app/features/dashboard/data/sample_products.dart';
import 'package:grace_and_gown_app/features/shop/products/models/products.dart';
import 'package:http/http.dart' as http;

/// Deterministic stand-in for the catalogue endpoints, installed through
/// `ApiClient.clientOverride` in tests that pump Home / Dashboard.
///
/// It serves the fixture catalogue as the *API JSON shape*, so controllers
/// parse real response envelopes without any test ever opening a socket.
class FakeCatalogueClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final uri = request.url;
    final path = uri.path;

    if (path == '/api/products') {
      // The curated 14 — same catalogue the home grid showed before the
      // API swap, so the existing heart/search assertions stay meaningful.
      var items = SampleProducts.items;
      final category = uri.queryParameters['category'];
      final search = uri.queryParameters['search'];
      if (category != null && category.isNotEmpty) {
        items = items.where((p) => p.category == category).toList();
      }
      if (search != null && search.isNotEmpty) {
        final needle = search.toLowerCase();
        items = items
            .where((p) =>
                p.name.toLowerCase().contains(needle) ||
                p.fabric.toLowerCase().contains(needle))
            .toList();
      }
      final sort = uri.queryParameters['sort'];
      if (sort == 'price_asc') {
        items = [...items]..sort((a, b) => a.price.compareTo(b.price));
      } else if (sort == 'price_desc') {
        items = [...items]..sort((a, b) => b.price.compareTo(a.price));
      } else if (sort == 'name') {
        items = [...items]
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      }

      final page = int.tryParse(uri.queryParameters['page'] ?? '') ?? 1;
      final limit = int.tryParse(uri.queryParameters['limit'] ?? '') ?? 50;
      final start = (page - 1) * limit;
      return _json({
        'items': items
            .skip(start)
            .take(limit)
            .map((product) => product.toJson())
            .toList(),
        'page': page,
        'limit': limit,
        'total': items.length,
      });
    }

    if (path.startsWith('/api/products/')) {
      final id = int.tryParse(path.split('/').last);
      final product = SampleProducts.items
          .where((p) => p.id == id)
          .cast<Product?>()
          .firstOrNull;
      if (product == null) {
        return _json(
          {'error': {'code': 'NOT_FOUND', 'message': 'Product not found.'}},
          status: 404,
        );
      }
      return _json(product.toJson());
    }

    if (path == '/api/categories') {
      return _json(GownCategory.all.map((c) => c.toJson()).toList());
    }

    // Auth/bookings/etc. are not exercised by these widget tests.
    return _json(<String, dynamic>{});
  }

  http.StreamedResponse _json(Object body, {int status = 200}) {
    final bytes = utf8.encode(jsonEncode(body));
    return http.StreamedResponse(
      Stream.value(bytes),
      status,
      contentLength: bytes.length,
      headers: const {'content-type': 'application/json'},
    );
  }
}
