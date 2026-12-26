import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Address of the RocksCart API. Set it at build time:
///   flutter run --dart-define=API_URL=http://192.168.1.20:4000
/// Without it, the Android emulator uses 10.0.2.2 (the computer running it) and
/// everything else uses localhost.
String defaultApiUrl() {
  const fromBuild = String.fromEnvironment('API_URL');
  if (fromBuild.isNotEmpty) return fromBuild;
  if (!kIsWeb && Platform.isAndroid) return 'http://10.0.2.2:4000';
  return 'http://localhost:4000';
}

/// An error the API returned, with its stable machine code (see the backend's docs/api.md).
class ApiException implements Exception {
  ApiException(this.status, this.code, this.message, [this.details]);
  final int status;
  final String code, message;
  final Object? details;

  /// True when the server could not be reached at all.
  bool get isNetwork => status == 0;

  @override
  String toString() => message;
}

/// Where the sign-in tokens are kept between launches.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String? refreshToken);
}

class SecureTokenStore implements TokenStore {
  static const _key = 'rockscart.refreshToken';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String? refreshToken) async {
    try {
      if (refreshToken == null) {
        await _storage.delete(key: _key);
      } else {
        await _storage.write(key: _key, value: refreshToken);
      }
    } catch (_) {
      // A phone without a keystore simply signs in again next time.
    }
  }
}

/// Keeps the token in memory only (tests).
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.value]);
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? refreshToken) async => value = refreshToken;
}

/// Thin client for the RocksCart API: JSON in and out, the access token on every call,
/// and one silent refresh when the token has expired.
class Api {
  Api({String? baseUrl, http.Client? client, TokenStore? tokens})
      : baseUrl = (baseUrl ?? defaultApiUrl()).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _tokens = tokens ?? SecureTokenStore();

  final String baseUrl;
  final http.Client _client;
  final TokenStore _tokens;
  final Random _random = Random.secure();

  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshing;

  /// Called when the session ends on the server (refresh refused), so the app can show the login screen.
  VoidCallback? onSignedOut;

  bool get hasSession => _refreshToken != null;

  static const Duration _timeout = Duration(seconds: 20);

  /// Loads the saved session; returns true if there is one to try.
  Future<bool> restoreSession() async {
    _refreshToken = await _tokens.read();
    return _refreshToken != null;
  }

  Future<void> setSession(Map<String, dynamic> auth) async {
    _accessToken = auth['accessToken'] as String?;
    _refreshToken = auth['refreshToken'] as String?;
    await _tokens.write(_refreshToken);
  }

  Future<void> clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    await _tokens.write(null);
  }

  /// A fresh key for one checkout attempt: repeating a request with the same key never makes a second order.
  String newIdempotencyKey() => List.generate(24, (_) => _random.nextInt(36).toRadixString(36)).join();

  /// Media URLs come back with the host the server was configured with. On a phone
  /// "localhost" means the phone itself, so point those at the API's host instead.
  String media(String? url) {
    if (url == null || url.isEmpty) return '';
    final u = Uri.tryParse(url);
    if (u == null || !u.hasScheme) return url;
    if (u.host == 'localhost' || u.host == '127.0.0.1') {
      final api = Uri.parse(baseUrl);
      return u.replace(scheme: api.scheme, host: api.host, port: api.hasPort ? api.port : null).toString();
    }
    return url;
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) => _send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body, Map<String, String>? headers]) => _send('POST', path, body: body ?? const {}, headers: headers);
  Future<dynamic> put(String path, [Object? body]) => _send('PUT', path, body: body);
  Future<dynamic> patch(String path, Object body) => _send('PATCH', path, body: body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path, {Object? body, Map<String, String>? query, Map<String, String>? headers, bool retried = false}) async {
    final uri = Uri.parse('$baseUrl/v1$path').replace(queryParameters: query);
    if (_accessToken == null && _refreshToken != null && !path.startsWith('/auth/')) await _refresh();
    final request = http.Request(method, uri)
      ..headers['accept'] = 'application/json'
      ..headers.addAll(headers ?? const {});
    if (_accessToken != null) request.headers['authorization'] = 'Bearer $_accessToken';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    late http.Response res;
    try {
      res = await http.Response.fromStream(await _client.send(request).timeout(_timeout));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(0, 'network', "Can't reach RocksCart. Check your internet connection and try again.");
    }
    if (res.statusCode == 401 && !retried && _refreshToken != null && !path.startsWith('/auth/')) {
      _accessToken = null;
      if (await _refresh()) return _send(method, path, body: body, query: query, headers: headers, retried: true);
    }
    final text = utf8.decode(res.bodyBytes);
    final Object? json = text.isEmpty ? null : _tryJson(text);
    if (res.statusCode >= 200 && res.statusCode < 300) return json;
    final err = json is Map && json['error'] is Map ? json['error'] as Map : const {};
    throw ApiException(
      res.statusCode,
      err['code'] as String? ?? 'request_failed',
      err['message'] as String? ?? 'Something went wrong. Please try again.',
      err['details'],
    );
  }

  static Object? _tryJson(String text) {
    try {
      return jsonDecode(text);
    } catch (_) {
      return null;
    }
  }

  /// Swaps the refresh token for a new pair. Calls made at the same moment share one refresh,
  /// because each refresh token works only once.
  Future<bool> _refresh() => _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    final token = _refreshToken;
    if (token == null) return false;
    try {
      final res = await _send('POST', '/auth/refresh', body: {'refreshToken': token});
      await setSession(res as Map<String, dynamic>);
      return true;
    } on ApiException catch (e) {
      // Offline, or the server is restarting: keep the session and try again later.
      if (!const {400, 401, 403}.contains(e.status)) rethrow;
      await clearSession();
      onSignedOut?.call();
      return false;
    }
  }
}
