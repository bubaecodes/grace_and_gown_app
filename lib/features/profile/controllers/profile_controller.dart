import 'dart:convert';

import 'package:get/get.dart';
import 'package:grace_and_gown_app/features/auth/data/auth_models.dart';
import 'package:grace_and_gown_app/features/auth/data/auth_repository.dart';
import 'package:grace_and_gown_app/utils/routes/routes.dart';
import 'package:grace_and_gown_app/utils/storage/app_storage.dart';

/// State for the Profile tab.
///
/// Fields hydrate from the cached `GET /user` payload painted instantly on
/// a relaunch, then refresh from the API in the background — so the header
/// is never blank while the network is slow. Everything else on the screen
/// reads from here.
class ProfileController extends GetxController {
  static ProfileController get instance => Get.find();

  final Rx<String> name = 'Amara Grace'.obs;
  final Rx<String> email = 'amara.grace@example.com'.obs;
  final Rx<String> phone = '+234 801 234 5678'.obs;

  @override
  void onInit() {
    super.onInit();
    _hydrateFromCache();
    refreshUser();
  }

  /// Paint from the cached session user before the network answers.
  void _hydrateFromCache() {
    final cached = AppStorage.userJson;
    if (cached == null) return;
    try {
      _apply(AuthUser.fromJson(jsonDecode(cached) as Map<String, dynamic>));
    } catch (_) {
      // Corrupt cache — the live fetch below replaces it anyway.
    }
  }

  /// `GET /user`. Failures keep whatever is already on screen: the cached
  /// copy (or mock defaults) beat an empty screen when offline. A 401 is
  /// handled globally by ApiClient, which clears the session and leaves.
  Future<void> refreshUser() async {
    if (!AppStorage.isLoggedIn) return;
    try {
      _apply(await AuthRepository.instance.currentUser());
    } catch (_) {
      // Keep the cached values; Profile stays usable offline.
    }
  }

  void _apply(AuthUser user) {
    name.value = user.name;
    email.value = user.email;
    phone.value = user.phone ?? phone.value;
  }

  /// First two initials for the avatar fallback (no image asset yet).
  String get initials {
    final parts = name.value
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2);
    return parts.map((p) => p[0].toUpperCase()).join();
  }

  /// Writes the edited profile fields back onto the reactive state, so the
  /// header card (and anything else reading it) updates immediately.
  /// Validation happens in the edit screen before this is called.
  void saveProfile({
    required String name,
    required String email,
    required String phone,
  }) {
    this.name.value = name;
    this.email.value = email;
    this.phone.value = phone;
  }

  /// Sign out and return to the login screen, clearing the nav stack.
  /// The repository revokes the token server-side and clears the local
  /// session either way, so a relaunch lands on login.
  Future<void> logout() async {
    await AuthRepository.instance.logout();
    Get.offAllNamed(Routes.loginScreen);
  }
}
