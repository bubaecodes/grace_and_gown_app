import 'package:get/get.dart';
import 'package:grace_and_gown_app/features/home/controllers/home_controller.dart';
import 'package:grace_and_gown_app/features/shop/products/models/products.dart';
import 'package:grace_and_gown_app/utils/states/load_state.dart';

/// Shared wishlist state for the session.
///
/// Stores product **ids** rather than instances so toggling from the card,
/// the product-details heart or the wishlist itself always agrees. Ids are
/// integers now (the API's `/products` shape); they resolve against the
/// catalogue loaded by [HomeController].
///
/// Registered by [DashboardScreen] — popping a pushed route (details,
/// category) won't dispose it; logging out of the dashboard will, which
/// gives each session a fresh wishlist.
class WishlistController extends GetxController {
  static WishlistController get instance => Get.find();

  /// Ids of the products the user has hearted.
  final RxSet<int> favoriteIds = <int>{}.obs;

  /// Where the list is in its load cycle.
  final Rx<LoadState> state = LoadState.loading.obs;

  /// (Re)loads the saved list. Phase 3 replaces this with `/wishlist`.
  Future<void> reload() async {
    state.value = LoadState.loading;
    try {
      await Future<void>.microtask(() {});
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

  /// Whether [id] is favourited. Reactive: safe to call inside `Obx`.
  bool isFavorite(int id) => favoriteIds.contains(id);

  /// Add the product if it isn't saved, remove it if it is.
  void toggle(Product product) {
    if (!favoriteIds.remove(product.id)) {
      favoriteIds.add(product.id);
    }
  }

  /// The saved products, in catalogue order.
  List<Product> get favorites {
    // `Get.put` is a no-op when Home is already live; it also covers tests
    // that pump the Wishlist tab on its own.
    final products = Get.put(HomeController()).products;
    return products.where((p) => favoriteIds.contains(p.id)).toList();
  }
}
