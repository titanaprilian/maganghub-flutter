import 'dart:convert';

import 'package:auto_attendance/attendance/data/auth_exceptions.dart';
import 'package:auto_attendance/attendance/data/cookie_session.dart';
import 'package:auto_attendance/attendance/data/credential_store.dart';
import 'package:http/http.dart' as http;

abstract interface class SiapAuthenticator {
  /// Returns a Monev Bearer access token.
  ///
  /// Throws [AuthCredentialsException] when the credentials are rejected.
  Future<String> login(SiapCredentials credentials);
}

final _csrfMeta = RegExp('<meta name="csrf-token" content="([^"]+)"');
const _maxRedirects = 10;

final class SiapSsoAuthenticator implements SiapAuthenticator {
  const new({
    required this.client,
    this.apiBase = 'https://monev-api.maganghub.kemnaker.go.id/api/v1',
    this.authBase = 'https://account.kemnaker.go.id',
  });

  final http.Client client;
  final String apiBase;
  final String authBase;

  @override
  Future<String> login(SiapCredentials credentials) async {
    final session = CookieSession(client);

    final ssoUrl = await _fetchSsoUrl(session);
    final state = Uri.parse(ssoUrl).queryParameters['state'];
    final csrf = await _fetchCsrf(session, ssoUrl);
    final redirectUri = await _submitCredentials(
      session,
      credentials,
      csrf,
      ssoUrl,
    );
    final code = await _followToCode(session, redirectUri);
    return await _exchangeCode(session, code, state);
  }

  Future<String> _fetchSsoUrl(CookieSession session) async {
    final response = await session.send(
      'GET',
      Uri.parse('$apiBase/auth/login'),
      headers: {
        'Accept': 'application/json',
        'X-Requested-With': 'XMLHttpRequest',
        'Referer': 'https://monev.maganghub.kemnaker.go.id/',
      },
    );
    _expectOk(response, 1);
    final url = response.body.trim().replaceAll('"', '');
    if (url.isEmpty) {
      throw const SsoFlowException(step: 1, message: 'Missing SSO URL.');
    }
    return url;
  }

  Future<String> _fetchCsrf(CookieSession session, String ssoUrl) async {
    final response = await session.send('GET', Uri.parse(ssoUrl));
    _expectOk(response, 2);
    final token = _csrfMeta.firstMatch(response.body)?.group(1);
    if (token == null) {
      throw const SsoFlowException(step: 2, message: 'Missing CSRF token.');
    }
    return token;
  }

  Future<String> _submitCredentials(
    CookieSession session,
    SiapCredentials credentials,
    String csrf,
    String ssoUrl,
  ) async {
    final response = await session.send(
      'POST',
      Uri.parse('$authBase/auth/login'),
      headers: {
        'X-CSRF-TOKEN': csrf,
        'X-Requested-With': 'XMLHttpRequest',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Origin': authBase,
        'Referer': ssoUrl,
      },
      body: jsonEncode({
        'username': credentials.username,
        'password': credentials.password,
      }),
    );
    if (response.statusCode != 200) {
      if (response.statusCode >= 400 && response.statusCode < 500) {
        throw const AuthCredentialsException();
      }
      throw SsoFlowException(
        step: 3,
        message: 'Login failed (HTTP ${response.statusCode}).',
      );
    }
    final redirect = _jsonMap(response.body)?['data'];
    final uri = redirect is Map<String, dynamic>
        ? redirect['redirect_uri']
        : null;
    if (uri is! String || uri.isEmpty) {
      throw const SsoFlowException(step: 3, message: 'Missing redirect URI.');
    }
    return uri;
  }

  Future<String> _followToCode(
    CookieSession session,
    String redirectUri,
  ) async {
    var url = Uri.parse(redirectUri);
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      final code = url.queryParameters['code'];
      if (code != null) return code;
      final response = await session.send('GET', url);
      final location = response.headers['location'];
      if (response.statusCode < 300 ||
          response.statusCode >= 400 ||
          location == null) {
        break;
      }
      url = url.resolve(location);
    }
    throw const SsoFlowException(step: 4, message: 'Missing OAuth code.');
  }

  Future<String> _exchangeCode(
    CookieSession session,
    String code,
    String? state,
  ) async {
    final response = await session.send(
      'GET',
      Uri.parse('$apiBase/auth/login/callback')
          .replace(queryParameters: {'code': code, 'state': ?state}),
      headers: {
        'Accept': 'application/json',
        'X-Requested-With': 'XMLHttpRequest',
      },
    );
    _expectOk(response, 5);
    final body = _jsonMap(response.body);
    final nested = body?['data'];
    final token =
        body?['access_token'] ??
        (nested is Map<String, dynamic> ? nested['access_token'] : null);
    if (token is! String || token.isEmpty) {
      throw const SsoFlowException(step: 5, message: 'Missing access token.');
    }
    return token;
  }

  void _expectOk(http.Response response, int step) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SsoFlowException(
        step: step,
        message: 'Unexpected HTTP ${response.statusCode}.',
      );
    }
  }
}

Map<String, dynamic>? _jsonMap(String body) {
  try {
    final decoded = jsonDecode(body);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}
