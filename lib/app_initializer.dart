import 'package:get/get.dart';
import 'package:grace_and_gown_app/core/network/api_client.dart';
import 'package:grace_and_gown_app/utils/routes/routes.dart';
import 'package:grace_and_gown_app/utils/storage/app_storage.dart';
import 'package:grace_and_gown_app/utils/toasts/custom_snackbar.dart';
import 'package:toastification/toastification.dart';

class AppInitializer {
  static Future<void> init() async {
    // Local storage (session token, wishlist, recent searches). Must finish
    // before runApp so the splash can read where to hand off to.
    await AppStorage.init();

    ApiClient.onUnauthorized = _handleUnauthorized;
  }

  /// The app's single 401 handler, fired by [ApiClient] the moment any
  /// endpoint answers `UNAUTHORIZED` — so one place clears an expired
  /// session and lands on login, no matter which screen discovered it.
  static void _handleUnauthorized() {
    // Nothing signed in (e.g. a failed login) — nothing to expire.
    if (!AppStorage.isLoggedIn) return;

    AppStorage.clearSession();

    CustomSnackBar.showSafe(
      title: 'Session Expired',
      message: 'Please sign in again to continue.',
      type: ToastificationType.warning,
    );

    if (Get.currentRoute != Routes.loginScreen) {
      Get.offAllNamed(Routes.loginScreen);
    }
  }
}
