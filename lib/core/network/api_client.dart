import 'dart:async';
import 'dart:convert';

import 'package:grace_and_gown_app/core/network/api_exception.dart';
import 'package:grace_and_gown_app/utils/storage/app_storage.dart';
import 'package:http/http.dart' as http;

class ApiClient {
  ApiClient({http.Client? client})
      : _client = client ?? clientOverride ?? http.Client();

  static const String baseUrl = 'https://graceandgown.thewarden.ng/api/';
  static void Function()? onUnauthorized;
  static http.Client? clientOverride;
  static const Duration _timeout = Duration(seconds: 15);

  final http.Client _client;

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) =>
      _send(_client.get(_uri(path, query), headers: _headers(auth: auth)));

  /// For endpoints that answer with a bare JSON array (e.g.
  /// `GET /categories`) instead of an object. Error handling is identical.
  Future<List<dynamic>> getList(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) =>
      _sendList(_client.get(_uri(path, query), headers: _headers(auth: auth)));

  Future<Map<String, dynamic>> post(
    String path, {
    Object? body,
    bool auth = true,
  }) =>
      _send(
        _client.post(
          _uri(path),
          headers: _headers(auth: auth, json: body != null),
          body: _encode(body),
        ),
      );

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? body,
    bool auth = true,
  }) =>
      _send(
        _client.patch(
          _uri(path),
          headers: _headers(auth: auth, json: body != null),
          body: _encode(body),
        ),
      );

  Future<Map<String, dynamic>> put(
    String path, {
    Object? body,
    bool auth = true,
  }) =>
      _send(
        _client.put(
          _uri(path),
          headers: _headers(auth: auth, json: body != null),
          body: _encode(body),
        ),
      );

  /// Deletes commonly answer `204 No Content`; [_decode] normalises an
  /// empty body to `{}` so callers always get a map back.
  Future<Map<String, dynamic>> delete(String path, {bool auth = true}) =>
      _send(_client.delete(_uri(path), headers: _headers(auth: auth)));

  // --- Internals --------------------------------------------------------

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: {...uri.queryParameters, ...query});
  }

  Map<String, String> _headers({required bool auth, bool json = false}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        // Only attached when a session exists — a missing token still
        // yields the server's 401 envelope, which callers handle uniformly.
        if (auth && (AppStorage.authToken?.isNotEmpty ?? false))
          'Authorization': 'Bearer ${AppStorage.authToken}',
      };

  String? _encode(Object? body) => body == null ? null : jsonEncode(body);

  Future<Map<String, dynamic>> _send(Future<http.Response> future) async {
    final decoded = await _sendRaw(future);
    if (decoded is Map<String, dynamic>) return decoded;
    // Empty 204 / non-object success bodies become an empty map.
    return const {};
  }

  Future<List<dynamic>> _sendList(Future<http.Response> future) async {
    final decoded = await _sendRaw(future);
    if (decoded is List<dynamic>) return decoded;
    // Some APIs wrap the array in `{ "items": [...] }`; accept that too.
    if (decoded is Map<String, dynamic> && decoded['items'] is List<dynamic>) {
      return decoded['items'] as List<dynamic>;
    }
    return const [];
  }

  Future<Object?> _sendRaw(Future<http.Response> future) async {
    final http.Response response;
    try {
      response = await future.timeout(_timeout);
    } on TimeoutException {
      throw const ApiException(
        code: 'NETWORK',
        message: 'The request timed out. Check your connection and try again.',
      );
    } catch (_) {
      // Socket-level failure (offline, DNS, refused): nothing reached the
      // server, so there is no envelope to parse.
      throw const ApiException(
        code: 'NETWORK',
        message: 'Could not reach the server. Check your connection and try again.',
      );
    }
    return _decode(response);
  }

  Object? _decode(http.Response response) {
    final status = response.statusCode;

    Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      // Empty 204s and non-JSON bodies fall through with json == null.
    }

    if (status >= 200 && status < 300) return json;

    // One expired-session bounce, whatever the endpoint. The hook decides
    // whether anything is actually signed in.
    if (status == 401) onUnauthorized?.call();

    final envelope = json is Map<String, dynamic> ? json : null;
    throw _apiException(status, envelope);
  }

  ApiException _apiException(int status, Map<String, dynamic>? json) {
    // Preferred shape: { "error": { "code": "...", "message": "..." } }.
    final envelope = json?['error'];
    if (envelope is Map<String, dynamic>) {
      return ApiException(
        code: (envelope['code'] as String?) ?? _codeFor(status),
        message: (envelope['message'] as String?) ?? _messageFor(status),
        statusCode: status,
      );
    }

    // Laravel-style fallback: { "message": "...", "errors": {...} }.
    final message = json?['message'];
    if (message is String && message.isNotEmpty) {
      return ApiException(code: _codeFor(status), message: message, statusCode: status);
    }

    return ApiException(code: _codeFor(status), message: _messageFor(status), statusCode: status);
  }

  String _codeFor(int status) => switch (status) {
        401 => 'UNAUTHORIZED',
        403 => 'FORBIDDEN',
        404 => 'NOT_FOUND',
        409 => 'CONFLICT',
        422 => 'VALIDATION_ERROR',
        429 => 'RATE_LIMITED',
        >= 500 => 'INTERNAL',
        _ => 'HTTP_$status',
      };

  String _messageFor(int status) => switch (status) {
        401 => 'Your session has expired. Please sign in again.',
        403 => 'You don\'t have permission to do that.',
        404 => 'We couldn\'t find what you were looking for.',
        409 => 'That action conflicts with the current state.',
        422 => 'Please check your details and try again.',
        429 => 'Too many attempts. Please wait a moment and try again.',
        >= 500 => 'Something went wrong on our end. Please try again.',
        _ => 'Something went wrong. Please try again.',
      };
}
