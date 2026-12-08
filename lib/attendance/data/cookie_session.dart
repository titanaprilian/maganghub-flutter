import 'package:http/http.dart' as http;

const _browserUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36 Edg/124.0.0.0';

const _cookieAttributes = {
  'path',
  'domain',
  'expires',
  'max-age',
  'secure',
  'httponly',
  'samesite',
};

final _cookiePair = RegExp(r'(?:^|,)\s*([^=;,\s]+)=([^;,]*)');

/// Sends requests without following redirects and replays cookies set by
/// earlier responses. Never logs request or response contents.
final class CookieSession {
  new(this._client);

  final http.Client _client;
  final Map<String, String> _cookies = {};

  Future<http.Response> send(
    String method,
    Uri url, {
    Map<String, String> headers = const {},
    String? body,
  }) async {
    final request = http.Request(method, url)
      ..followRedirects = false
      ..headers.addAll({
        'User-Agent': _browserUserAgent,
        'Accept-Language': 'id-ID,id;q=0.9,en-US;q=0.8,en;q=0.7',
        ...headers,
      });
    if (_cookies.isNotEmpty) {
      request.headers['Cookie'] = _cookies.entries
          .map((entry) => '${entry.key}=${entry.value}')
          .join('; ');
    }
    if (body != null) request.body = body;
    final response = await http.Response.fromStream(
      await _client.send(request),
    );
    _remember(response.headers['set-cookie']);
    return response;
  }

  void _remember(String? setCookie) {
    if (setCookie == null) return;
    for (final match in _cookiePair.allMatches(setCookie)) {
      final name = match.group(1)!;
      if (_cookieAttributes.contains(name.toLowerCase())) continue;
      _cookies[name] = match.group(2)!;
    }
  }
}
