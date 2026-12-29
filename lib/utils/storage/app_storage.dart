import 'package:shared_preferences/shared_preferences.dart';

/// The few things the app remembers between launches.
///
/// Initialised once from `AppInitializer.init()` before `runApp`. Until that
/// completes every read falls back to its default and writes are dropped —
/// that keeps widgets and tests safe to use without awaiting anything (the
/// boot smoke test pumps the real entry point and never touches prefs).
class AppStorage {
  AppStorage._();

  static SharedPreferences? _prefs;

  /// Load the store. Safe to call more than once.
  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  static const _seenOnboardingKey = 'seen_onboarding';
  static const _authTokenKey = 'auth_token';
  static const _userJsonKey = 'user_json';
  static const _wishlistKey = 'wishlist_ids';
  static const _recentSearchesKey = 'recent_searches';

  // --- Onboarding ---

  /// Whether the liquid-swipe intro has been completed at least once.
  static bool get seenOnboarding =>
      _prefs?.getBool(_seenOnboardingKey) ?? false;

  static set seenOnboarding(bool value) =>
      _prefs?.setBool(_seenOnboardingKey, value);

  // --- Session ---

  /// The Sanctum bearer token for the current session. Null means signed
  /// out — this single value *is* the session.
  static String? get authToken => _prefs?.getString(_authTokenKey);

  static set authToken(String? value) {
    if (value == null) {
      _prefs?.remove(_authTokenKey);
    } else {
      _prefs?.setString(_authTokenKey, value);
    }
  }

  /// Cached `GET /user` payload (JSON), so the Profile tab can paint
  /// instantly on a relaunch while a fresh fetch runs in the background.
  static String? get userJson => _prefs?.getString(_userJsonKey);

  static set userJson(String? value) {
    if (value == null) {
      _prefs?.remove(_userJsonKey);
    } else {
      _prefs?.setString(_userJsonKey, value);
    }
  }

  /// Whether a usable session exists. Derived from the token rather than a
  /// separate flag, so a stale flag can never strand a signed-out user —
  /// and signing out is exactly [clearSession].
  static bool get isLoggedIn => authToken?.isNotEmpty ?? false;

  /// Drop everything session-scoped: token and cached user. Leaves
  /// onboarding, wishlist and recent searches untouched.
  static void clearSession() {
    authToken = null;
    userJson = null;
  }

  // --- Wishlist ---

  /// Hearted product ids, persisted so favourites survive a restart.
  static List<String> get wishlistIds =>
      _prefs?.getStringList(_wishlistKey) ?? const <String>[];

  static set wishlistIds(List<String> value) =>
      _prefs?.setStringList(_wishlistKey, value);

  // --- Search ---

  /// Recent search queries, newest first (capped by the caller).
  static List<String> get recentSearches =>
      _prefs?.getStringList(_recentSearchesKey) ?? const <String>[];

  static set recentSearches(List<String> value) {
    _prefs?.setStringList(_recentSearchesKey, value);
  }
}
