import 'dart:convert';

import 'package:grace_and_gown_app/core/network/api_client.dart';
import 'package:grace_and_gown_app/core/network/api_exception.dart';
import 'package:grace_and_gown_app/core/network/endpoints.dart';
import 'package:grace_and_gown_app/features/auth/data/auth_models.dart';
import 'package:grace_and_gown_app/utils/storage/app_storage.dart';

class AuthRepository {
  AuthRepository._();

  static final AuthRepository instance = AuthRepository._();
  final ApiClient _api = ApiClient();

  /// Create an unverified account. Returns the email so the verify screen
  /// knows which inbox to expect the 6-digit code in. No session yet —
  /// verification (or login later) issues the token.
  Future<String> signup({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    await _api.post(
      Endpoints.signup,
      body: {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'password': password,
      },
      auth: false,
    );
    return email;
  }

  /// Sign in and persist the session. Throws [ApiException] with
  /// `EMAIL_NOT_VERIFIED` (403) when the account still needs verifying.
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final session = AuthSession.fromJson(
      await _api.post(
        Endpoints.login,
        body: {'email': email, 'password': password},
        auth: false,
      ),
    );
    _saveSession(session);
    return session;
  }

  /// Activate the account. The server answers with a fresh token+user, so
  /// verifying signs the user straight in — same persistence as login.
  Future<AuthSession> verifyEmail({
    required String email,
    required String code,
  }) async {
    final session = AuthSession.fromJson(
      await _api.post(
        Endpoints.verifyEmail,
        body: {'email': email, 'code': code},
        auth: false,
      ),
    );
    _saveSession(session);
    return session;
  }

  /// 60s cooldown per email, enforced server-side (429 carries the message).
  Future<void> resendCode({required String email}) => _api.post(
    Endpoints.resendCode,
    body: {'email': email},
    auth: false,
  );

  /// Never reveals whether the email exists — a200 either way.
  Future<void> forgotPassword({required String email}) => _api.post(
    Endpoints.forgotPassword,
    body: {'email': email},
    auth: false,
  );

  /// 30s cooldown, enforced server-side.
  Future<void> resendReset({required String email}) => _api.post(
    Endpoints.resendReset,
    body: {'email': email},
    auth: false,
  );

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) =>
      _api.post(
        Endpoints.resetPassword,
        body: {'email': email, 'code': code, 'newPassword': newPassword},
        auth: false,
      );

  /// Revoke the server-side token, then drop the local session either way —
  /// a network hiccup must not leave the user "signed in" on a dead token.
  Future<void> logout() async {
    try {
      await _api.post(Endpoints.logout);
    } on ApiException {
      // Best-effort revoke; the local sign-out below always runs.
    } finally {
      AppStorage.clearSession();
    }
  }

  /// `GET /user` — also refreshes the cached copy the Profile tab reads.
  Future<AuthUser> currentUser() async {
    final user = AuthUser.fromJson(await _api.get(Endpoints.user));
    _cacheUser(user);
    return user;
  }

  void _saveSession(AuthSession session) {
    AppStorage.authToken = session.token;
    _cacheUser(session.user);
  }

  void _cacheUser(AuthUser user) =>
      AppStorage.userJson = jsonEncode(user.toJson());
}
