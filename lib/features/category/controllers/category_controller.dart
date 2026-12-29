import 'package:get/get.dart';
import 'package:grace_and_gown_app/features/category/data/gown_categories.dart';
import 'package:grace_and_gown_app/features/shop/data/product_repository.dart';
import 'package:grace_and_gown_app/utils/states/load_state.dart';

/// State behind the Category tab's card grid.
///
/// Replaces the old local list with live `/categories` data (covers, counts
/// and titles all come from the server). [state] drives the existing
/// loading/error/retry UI.
class CategoryController extends GetxController {
  static CategoryController get instance => Get.find();

  /// Where the grid is in its load cycle.
  final Rx<LoadState> state = LoadState.loading.obs;

  /// Live categories, newest server data first.
  final RxList<GownCategory> categories = <GownCategory>[].obs;

  /// (Re)loads the category list from the API.
  Future<void> reload() async {
    state.value = LoadState.loading;
    try {
      final fetched = await ProductRepository.instance.fetchCategories();
      if (isClosed) return;
      categories.assignAll(fetched);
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
}
