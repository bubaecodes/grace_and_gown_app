import 'package:get/get.dart';
import 'package:grace_and_gown_app/features/category/data/gown_categories.dart';
import 'package:grace_and_gown_app/features/shop/data/product_repository.dart';
import 'package:grace_and_gown_app/features/shop/products/models/products.dart';
import 'package:grace_and_gown_app/utils/states/load_state.dart';

/// Sort choices offered by the filter button beside the home search bar.
enum HomeSort { featured, priceAscending, priceDescending, name }

extension HomeSortLabel on HomeSort {
  String get label => switch (this) {
        HomeSort.featured => 'Featured',
        HomeSort.priceAscending => 'Price: low to high',
        HomeSort.priceDescending => 'Price: high to low',
        HomeSort.name => 'Name: A to Z',
      };

  /// The equivalent `sort` query value for `GET /products`. Kept here so the
  /// UI vocabulary and the API vocabulary stay in one place.
  String? get apiValue => switch (this) {
        HomeSort.featured => null,
        HomeSort.priceAscending => 'price_asc',
        HomeSort.priceDescending => 'price_desc',
        HomeSort.name => 'name',
      };
}

/// Live catalogue state behind the home grid and the search screen.
///
/// Fetches the whole catalogue once via [ProductRepository], then filters
/// and sorts locally — typing stays instant and both screens share one
/// source of truth. Loading/error/retry flow through [state], which the
/// screens already render via `AppLoadSwitch`.
class HomeController extends GetxController {
  static HomeController get instance => Get.find();

  /// Live text in the search field.
  final RxString query = ''.obs;

  /// Active sort — [HomeSort.featured] keeps the server's order.
  final Rx<HomeSort> sort = HomeSort.featured.obs;

  /// Where the grid is in its load cycle.
  final Rx<LoadState> state = LoadState.loading.obs;

  /// The fetched catalogue (all pages), in server order.
  final RxList<Product> products = <Product>[].obs;

  /// Live categories for the chip row; falls back to [GownCategory.all].
  final RxList<GownCategory> categories = <GownCategory>[].obs;

  /// (Re)loads the grid's data from the API.
  Future<void> reload() async {
    state.value = LoadState.loading;
    try {
      final fetched = await ProductRepository.instance.fetchAllProducts();
      if (isClosed) return;
      products.assignAll(fetched);

      // Categories are decoration for Home: a failure keeps the static
      // fallback rather than taking down the whole grid.
      try {
        final live = await ProductRepository.instance.fetchCategories();
        if (live.isNotEmpty) categories.assignAll(live);
      } catch (_) {
        // Keep whatever is already loaded.
      }
      if (categories.isEmpty) categories.assignAll(GownCategory.all);
      if (isClosed) return;
      state.value = LoadState.data;
    } catch (_) {
      if (isClosed) return;
      state.value = LoadState.error;
    }
  }

  @override
  void onInit() {
    super.onInit();
    reload();
  }

  /// True when the sort chip on the filter button should be lit.
  bool get hasSort => sort.value != HomeSort.featured;

  /// What the home grid should render for the current [query] and [sort].
  List<Product> get visibleProducts {
    final needle = query.value.trim().toLowerCase();

    final filtered = products.where((product) {
      if (needle.isEmpty) return true;
      return product.name.toLowerCase().contains(needle) ||
          product.category.toLowerCase().contains(needle);
    }).toList();

    final int Function(Product, Product)? compare = switch (sort.value) {
      HomeSort.priceAscending => (a, b) => a.price.compareTo(b.price),
      HomeSort.priceDescending => (a, b) => b.price.compareTo(a.price),
      HomeSort.name =>
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      HomeSort.featured => null,
    };

    if (compare != null) filtered.sort(compare);
    return filtered;
  }
}
