# Grace & Gown API Integration — Spec

**Source of truth for requests/responses:** `api-reference.md` (repo root).
**Base URL:** `https://graceandgown.thewarden.ng/api/`
**Auth:** Laravel Sanctum Bearer token — login/verify return `{ token, user }`; every later request sends `Authorization: Bearer <token>`.

---

## 1. Decisions

| Decision | Choice | Why |
|---|---|---|
| HTTP package | `http` | Official, minimal; one hand-rolled `ApiClient` wrapper is easier to learn/debug than `dio` interceptors |
| Product model | Align to API shape (`int id`, `int price`, add `priceLabel`, `rentalDays`) | No permanent translation layer; UI displays `priceLabel` as-is |
| Execution | Phase by phase, each with an acceptance gate | Verify against the live API before building on top of it |
| Error handling | One error type (`ApiException`) thrown by `ApiClient`, caught by controllers | Controllers never parse status codes or envelopes themselves |
| Session storage | `AppStorage.authToken` (String?) — `isLoggedIn` becomes a **derived** getter | A stale boolean flag can never strand a signed-out user |

---

## 2. Architecture

Three layers; each phase adds repositories + rewires controllers, never rewrites UI.

```
lib/
├── core/network/                  ← Phase 0: build once, reuse everywhere
│   ├── endpoints.dart             path constants (no magic strings)
│   ├── api_exception.dart         the only error type controllers catch
│   └── api_client.dart            base URL, JSON, Bearer header, envelope parsing
└── features/<domain>/data/        ← one repository per domain
    ├── auth_models.dart           AuthUser, AuthSession
    └── auth_repository.dart       one method per auth endpoint
```

**Rules:**
- Controllers call repositories; repositories call `ApiClient`; only `ApiClient` speaks HTTP.
- `ApiClient` turns *every* failure (server envelope, timeout, socket error) into `ApiException(code, message, statusCode)`.
- Error envelope: `{ "error": { "code": "...", "message": "..." } }` → `message` is shown to the user, `code` is branched on.
- Money = integer NGN; display strings arrive as `priceLabel`.
- References (`GG-####`, `PAY-####`) are server-generated; never fabricated client-side.

---

## 3. Phase 0 — Network core

### 3.1 `pubspec.yaml`
Add under `dependencies:`:
```yaml
http: ^1.2.0
```
Run `flutter pub get`.

### 3.2 `lib/core/network/api_exception.dart` (new)
```dart
class ApiException implements Exception {
  const ApiException({required this.code, required this.message, this.statusCode});
  final String code;       // envelope code, or local fallback: NETWORK, HTTP_<status>
  final String message;    // safe to show in a snackbar
  final int? statusCode;   // null for local failures

  bool get isNetwork => code == 'NETWORK';
  bool get isUnauthorized => statusCode == 401;
}
```

### 3.3 `lib/core/network/endpoints.dart` (new)
Constants for every path in `api-reference.md`, grouped by domain (auth, catalogue, wishlist, payments, bookings, profile, addresses, payment-methods, notifications, security-settings). Parameterised paths as functions, e.g. `paymentStatus(ref) => 'payments/$ref/status'`.

### 3.4 `lib/core/network/api_client.dart` (new)
- `static const baseUrl = 'https://graceandgown.thewarden.ng/api/'`
- Verbs: `get/post/patch/put/delete(path, {body, query, auth})` → `Future<Map<String, dynamic>>`
- Headers: `Accept: application/json`; `Content-Type` only when a body exists; `Authorization` only when `auth && AppStorage.authToken != null`
- Timeout: 15s → `ApiException(code: 'NETWORK', ...)`
- Socket/DNS failures → `ApiException(code: 'NETWORK', message: 'Could not reach the server...')`
- Decode: 2xx → parsed map (204/empty → `{}`); non-2xx → parse envelope, fall back to `{"message"}` (Laravel style), fall back to per-status default text. Status→code map: 401 `UNAUTHORIZED`, 403 `FORBIDDEN`, 404 `NOT_FOUND`, 409 `CONFLICT`, 422 `VALIDATION_ERROR`, 429 `RATE_LIMITED`, 5xx `INTERNAL`.
- **Global 401 handler:** `static void Function()? onUnauthorized` — invoked on any 401 response before throwing, so one handler bounces the app to login no matter which screen discovered the expired session.

### 3.5 `lib/utils/storage/app_storage.dart` (modify)
- Add `authToken` (String?) and `userJson` (String?) getters/setters (null → remove key).
- `isLoggedIn` getter → `authToken?.isNotEmpty ?? false` (**delete** the old bool flag key and setter).
- Add `clearSession()` → clears `authToken` + `userJson` only (keeps onboarding/wishlist/searches).

### 3.6 `lib/app_initializer.dart` (modify)
After `AppStorage.init()`, register the 401 hook:
- If no session exists → do nothing (nothing to expire).
- Else: `AppStorage.clearSession()`, show "Session Expired" warning toast, `Get.offAllNamed(Routes.loginScreen)` when not already there.

### 3.7 Acceptance gate — do not start Phase 1 until all pass
```powershell
curl https://graceandgown.thewarden.ng/api/health
curl "https://graceandgown.thewarden.ng/api/products?limit=2"
curl -X POST https://graceandgown.thewarden.ng/api/auth/signup -H "Content-Type: application/json" -d '{"fullName":"Test User","email":"test@example.com","phone":"+2348011111111","password":"Password1"}'
```
- All three return real JSON.
- **Image check:** take `image` from a product response and confirm whether `https://graceandgown.thewarden.ng/<image>` serves it (decides `Image.network` vs asset loading in Phase 2).

**Gate result (2026-11-24): PASSED**
- `/health` → `{"status":"ok"}` · `/products?limit=2` → full envelope with 74 items
- `/auth/signup` → `{"message":"Verification code sent","email":"..."}` (201)
- Error envelopes verified live: 422 `VALIDATION_ERROR` · 403 `EMAIL_NOT_VERIFIED` · 401 `UNAUTHORIZED` — all parse through `ApiClient` as designed
- **Catalogue re-check (same day):** seeded and live — `total: 74`, `/categories` returns all 5 with counts (White 18, Court 13, Trad 15, Accessories 13, Reception 15)
- **Image question resolved:** real `image` values are absolute URLs (`https://graceandgown.thewarden.ng/images/gown_1.jpg`), not the relative `assets/images/products/...` shown in the reference doc → Phase 2 loads with `Image.network(image)` directly, no prefixing
- **New finding:** `priceLabel` arrives as `"?105,000 / 3 days"` — a literal `?` instead of `₦` (server-side encoding). Normalise in `Product.fromJson` (`replaceFirst(RegExp(r'^\?'), '₦')`) so the UI never shows `?`

---

## 4. Phase 1 — Auth

**Status: code complete, `flutter analyze` clean, all 38 tests pass.** Live curls confirmed the 403-`EMAIL_NOT_VERIFIED`, 401 and 422 branches; the full in-app journey (code from email → verify → login → relaunch → logout) is the remaining manual gate.

### 4.1 `lib/features/auth/data/auth_models.dart` (new)
- `AuthUser`: `id` (int), `name`, `email`, `phone` (String?) + `fromJson`/`toJson`.
- `AuthSession`: `token` + `user`; `fromJson` reads `{ token, user }`.

### 4.2 `lib/features/auth/data/auth_repository.dart` (new)
Singleton (`AuthRepository.instance`). Methods (all paths via `Endpoints`):

| Method | Endpoint | Notes |
|---|---|---|
| `signup(fullName, email, phone, password)` | POST `auth/signup` | returns the email (for the verify screen); no session yet |
| `login(email, password)` | POST `auth/login` | returns `AuthSession`, **persists token + user** |
| `verifyEmail(email, code)` | POST `auth/verify-email` | returns `AuthSession`, persists it (verification signs the user in) |
| `resendCode(email)` | POST `auth/resend-code` | 60s cooldown server-side |
| `forgotPassword(email)` | POST `auth/forgot-password` | never reveals whether the email exists |
| `resendReset(email)` | POST `auth/resend-reset` | 30s cooldown |
| `resetPassword(email, code, newPassword)` | POST `auth/reset-password` | |
| `logout()` | POST `auth/logout` | best-effort server revoke (`on ApiException` swallowed), then **always** `AppStorage.clearSession()` |
| `currentUser()` | GET `user` | also refreshes `AppStorage.userJson` cache |

### 4.3 Controller wiring (modify in place — UI and validators unchanged)

**`login_controller.dart`**
- Add `RxBool isLoading`.
- New signature: `Future<void> login(GlobalKey<FormState> formKey, {required String email, required String password})` — the form widget owns the text controllers, so it passes the values.
- Flow: validate → unfocus → loading on → `AuthRepository.login` → `Get.offAllNamed(dashboardScreen)` → loading off (`finally`).
- `on ApiException`: `code == 'EMAIL_NOT_VERIFIED'` → snackbar + `Get.toNamed(verifyEmailScreen, arguments: email)`; otherwise snackbar with `e.message`.

**`login_form.dart`**
- Replace the hand-rolled `InkWell` button with `Obx(() => AppPrimaryButton(text: 'Login', isLoading: controller.isLoading.value, onTap: ...))` (matches the signup form; gives the spinner for free), passing `_emailController.text.trim()` / `_passwordController.text`.

**`signup_controller.dart`**
- Replace the `Future.delayed` mock with `AuthRepository.signup(...)`.
- Success → existing "Account Created" toast + `Get.toNamed(verifyEmailScreen, arguments: email)` (already wired).
- `on ApiException` → error toast with `e.message` (duplicate email = 422 envelope).

**`verify_email_controller.dart`**
- `verifyEmail()` → `AuthRepository.verifyEmail(email, code)` → success toast → `Get.offAllNamed(dashboardScreen)`. Remove `AppStorage.isLoggedIn = true` (the token decides now).
- `resendEmail()` → async `AuthRepository.resendCode(email)`; restart the 60s countdown either way (success → success toast, failure → server message, e.g. cooldown 429).

**`forgot_password_controller.dart`**
- `sendResetLink()` → `AuthRepository.forgotPassword(email)`; keep navigation to `resetLinkScreen` with the email argument.

**`reset_link_controller.dart`**
- `resendEmail()` → `AuthRepository.resendReset(email)` (30s cooldown matches existing countdown).

**`confirm_password_controller.dart`**
- Add `RxString email` read from `Get.arguments` in a new `onInit` (the reset-link screen already passes it; today it is dropped).
- `resetPassword()` → `AuthRepository.resetPassword(email, code, newPassword)`; success → existing `ResetCompleteSheet.show()` (its button already lands on login).

**`profile_controller.dart`**
- `logout()` → `async`: `await AuthRepository.logout()` then `Get.offAllNamed(loginScreen)`.
- `onInit()`: hydrate `name/email/phone` from cached `AppStorage.userJson` (instant paint), then `await AuthRepository.currentUser()` to refresh; keep cached values on non-auth failures.

### 4.4 Acceptance gate
- Signup → real6-digit code by email → verify → lands on dashboard with a stored token.
- Kill app → relaunch → skips to dashboard (splash reads derived `isLoggedIn`).
- Login with wrong password → 422 message shown; unverified email → 403 `EMAIL_NOT_VERIFIED` → verify screen.
- `GET /user` populates the Profile tab.
- Logout → server token revoked → relaunch lands on login.
- Manually corrupt/delete the token → any request bounces to login via the 401 hook.

---

## 5. Phase 2 — Catalogue

**Status: code complete and verified — `flutter analyze` clean, all 38 tests pass, live gate passed (results below).**

### 5.1 Decisions (before coding)

| Decision | Choice | Why |
|---|---|---|
| Data shape | `Product.id: int`, `Product.price: int` + `priceLabel: String`, `rentalDays: int`, `currency: String` | Match the API exactly; no translation layer. UI shows `priceLabel`, sorting uses integer `price` |
| Sample data | `SampleProducts` kept **only** as fixture data for widget tests | Tests assert names like `Aurelia Lace Gown`; no test should ever touch the network |
| Test seam | `ApiClient.clientOverride` (static, test-only) so a fake `http.Client` can serve sample JSON | Existing screens instantiate controllers internally; overriding the HTTP client keeps every screen/test unchanged in spirit and deterministic |
| Loading strategy | Home fetches the **whole** catalogue once (pages of 50, loop until `total`) | 74 products > the 50-per-page cap; one fetch per session, then filter/sort locally for instant typing |
| Server params | Repository supports `search`, `category`, `sort`, `page`, `limit`; CategoryProducts uses `category`, Home uses the paged fetch | API query features are implemented and curl-verified, but per-keystroke requests would lag and break the existing instant-search UX |
| Images | One `AppImage` widget: `http(s)` → `Image.network`, otherwise `Image.asset` | Live API gives absolute URLs; test fixtures and any future relative paths stay asset-based |
| Wishlist during Phase 2 | `WishlistController.favoriteIds` becomes `RxSet<int>` | Product ids are ints now; persistence bridge to `AppStorage.wishlistIds` (List\<String\>) is Phase 3 |

### 5.2 Files to create

- **`lib/features/shop/products/models/products.dart`** (rewrite): API-shaped `Product` with `factory fromJson`, `toJson`, and label normalisation:
  - `priceLabel`: replace a leading literal `?` with `₦`; if missing, build `₦<grouped price> / <rentalDays> days` from the integers.
  - `imageAspect` defaults to `0.8`; `sizes` defaults to `[]`; unknown strings default to `''`.
- **`lib/features/shop/data/product_repository.dart`** (new): singleton, owns one `ApiClient`.
  - `ProductPage` (`items`, `page`, `limit`, `total`) + `fromJson` reading the `{ items, ... }` envelope.
  - `fetchProducts({String? search, String? category, String? sort, int page = 1, int limit = 50})` → `ProductPage`.
  - `fetchAllProducts({String? search, String? category, String? sort})` → `List<Product>`: first page, then remaining pages until `total` (hard cap 10 pages to avoid a runaway server).
  - `fetchProduct(int id)` → `Product` via `Endpoints.product(id)`.
  - `fetchCategories()` → `List<GownCategory>` via `Endpoints.categories`.
- **`lib/common/widgets/app_image.dart`** (new): `AppImage(path, fit, ...)` chooses `NetworkImage` for `http` paths, `AssetImage` otherwise, with a themed fallback icon on error.
- **`test/helpers/fake_catalogue_client.dart`** (new): `http.Client` serving `/products` (filtered/paged from `SampleProducts.all` via `Product.toJson`), `/products/{id}`, and `/categories` (from `GownCategory.all` + `Product.toJson`); `{}` for anything else. Installed through `ApiClient.clientOverride` in the `setUp` of every test that pumps Home/Dashboard.

### 5.3 Files to modify

- **`lib/core/network/api_client.dart`**: add `static http.Client? clientOverride`; default constructor uses `client ?? clientOverride ?? http.Client()`.
- **`lib/features/dashboard/data/sample_products.dart`**: convert fixture data to the new `Product` shape (numeric ids/int prices + labels + rentalDays). No product names change.
- **`lib/features/category/data/gown_categories.dart`**: add `factory fromJson` (icon name → `IconData` map for the five known names, fallback `Icons.checkroom_outlined`), `count` from API (fallback: computed from `SampleProducts.all` when absent), `toJson`; keep `GownCategory.all` as the static fallback.
- **`lib/features/home/controllers/home_controller.dart`**: `RxList<Product> products`, `RxList<GownCategory> categories`; `reload()` fetches all products + categories (category failure is best-effort → static list), sets `LoadState.error` only if products fail; `visibleProducts` filters/sorts the loaded list locally using integer `price` (no regex parsing).
- **`lib/features/home/widgets/category_row.dart`**: read categories from `HomeController.instance.categories` via `Obx`, falling back to `GownCategory.all`.
- **`lib/features/category/controllers/category_controller.dart`**: `reload()` fetches `fetchCategories()` into `RxList<GownCategory>`; keeps `LoadState` loading/data/error.
- **`lib/features/category/screens/category_screen.dart`**: grid iterates the controller's live categories.
- **`lib/features/category/screens/category_products_screen.dart`**: `_load()` calls `fetchProducts(category: _category.label)` (paged) into `_products`; count and grid use that list.
- **`lib/features/home/widgets/product_card.dart`**, **`lib/features/shop/products/screens/product_details_screen.dart`**, **`lib/features/category/screens/category_screen.dart`**: `Image.asset(...)` → `AppImage(...)`; `product.price` → `product.priceLabel` in text.
- **`lib/features/wishlist/controllers/wishlist_controller.dart`**: `RxSet<int>` ids; `isFavorite(int)`, `toggle(Product)` unchanged in behaviour.
- **Tests that pump Home/Dashboard** (`home_smoke_test`, `search_screen_test`, `wishlist_smoke_test`, `bookings_smoke_test`, `notifications_smoke_test`): install `ApiClient.clientOverride = FakeCatalogueClient()` in `setUp`, reset in `tearDown`. No assertions change.

### 5.4 Acceptance gate — do not start Phase 3 until all pass

**Static/deterministic:**
- `flutter analyze` → no issues.
- `flutter test` → all 38 existing tests pass unchanged assertions (sample names, "1 result for lace", wishlist heart/unheart).

**Live API (verified with curl, body files where JSON is involved):**
- `GET /products?limit=2` → envelope with real items and `total: 74`.
- `GET /products/1` → single product object, `id: 1`.
- `GET /categories` → 5 categories with live counts and `icon` names.
- `GET /products?search=Gown%2001&limit=2` → filtered subset.
- `GET /products?category=White&limit=2` → only White products.
- `GET /products?sort=price_asc&limit=2` → two cheapest, ascending prices.
- `GET https://graceandgown.thewarden.ng/images/gown_1.jpg` → HTTP 200 image bytes (confirms `AppImage.network` path).

**Manual app gate:** Home shows live `Gown NN` cards with ₦ labels (no `?`), category chips/cards show live covers and counts, tapping a card opens live products, details screen shows the network hero image, search filters instantly, offline → retry state on the grid.

**Gate result (2026-11-24): PASSED**
- `flutter analyze` → no issues; `flutter test` → all 38 pass with original assertions (fixture client serves the curated 14 so the first hearted card is still "Aurelia Lace Gown").
- Live responses: `/products?limit=2` → `total: 74` · `/products/1` → single object · `/categories` → 5 categories with live counts/icons/covers · `search=Gown%2001` → `total: 1` · `category=White` → 18 items · `sort=price_asc` → ₦35,000 then ₦75,000 · page 2 (`limit=50`) → 24 items (50 + 24 = 74, so the page loop terminates correctly).
- Image URL → `HTTP 200 | image/jpeg | 179512 bytes` for `gown_1.jpg`, confirming `AppImage`'s network branch.
- **New finding:** `/categories` answers with a **bare JSON array**, not `{ items: [...] }` — added `ApiClient.getList()` for this shape. A wrapped `{"items":[...]}` response is accepted too.
- Manual app gate (in-app visual check) still open — same category as Phase 1's manual journey.

---

## 6. Phases 3–5 (sketch — detail at each check-in)

- **Phase 3 — Wishlist:** server-backed `GET/POST/DELETE /wishlist/{id}` (adds are idempotent → optimistic toggle); bridge `RxSet<int>` ↔ `AppStorage.wishlistIds` with `.toString()`.
- **Phase 4 — Profile cluster:** Profile `PATCH`, Addresses CRUD + default, Payment methods CRUD + default, Notifications (list/read/read-all/clear), Security settings `GET/PUT` — five repetitions of fetch → `Rx` → mutate → envelope-error pattern.
- **Phase 5 — Payments + Bookings:** `POST /payments/initialize` → if `pending`, poll `GET /payments/{ref}/status` until `success` → `POST /bookings`; branch on `PAYMENT_NOT_FOUND` (402), `PAYMENT_NOT_COMPLETE` (402), `PAYMENT_ALREADY_USED` (409); `GET /bookings/upcoming`; `DELETE /bookings/{ref}` with 409 `CONFLICT`; replace the mock body of `PaymentController.pay()` (its doc comment marks the spot) and delete the `_paySeq` fake-reference generator.

---

## 7. Known gotchas

1. **Product model mismatch** (Phase 2): local `String id`/`String price` vs API `int`/`int` + `priceLabel`. Decided: align to API; wishlist ids serialize with `.toString()` at the boundary.
2. **Product images:** the reference doc's `assets/images/products/...` example is outdated — the live API returns **absolute URLs** (`https://graceandgown.thewarden.ng/images/gown_1.jpg`). `AppImage` uses `Image.network` for those (verified HTTP 200) and `Image.asset` for fixture paths. No base-URL prefix needed.
2b. **`priceLabel` encoding:** live labels contain a literal `?` where `₦` should be (`"?105,000 / 3 days"`). Fix once in `Product.fromJson` by replacing a leading `?` with `₦`; integer `price` remains the source of truth. Re-check after any server-side fix — the replacement is a no-op once the server sends `₦` correctly.
2c. **Category icons:** live `/categories` returns Material icon *names* (`diamond_outlined`, `account_balance_outlined`, `emoji_people_outlined`, `watch_outlined`, `celebration_outlined`), not the reference doc's `white_gown` style. Phase 2 needs a small name→`IconData` map (GetX already bundles `Iconsax`; use Material `Icons` where names match).
3. **Client validators are stricter than the API** (password: uppercase + symbol required locally vs letter+number ≥8 server-side; phone: 10 digits locally vs `^\+?[0-9 ]{7,20}$` server-side). Stricter is safe — server 422s still surface through the envelope for anything that slips past.
4. **`recent searches` / promo carousels are client-side** — no endpoints exist; leave as-is.
5. **Rate limits are server-enforced:** verify 10/min, resend 60s, resend-reset 30s, reset 10/min → always show the server's 429 message.
