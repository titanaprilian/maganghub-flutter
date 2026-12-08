import 'dart:convert';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _ssoUrl = 'https://account.kemnaker.go.id/oauth?state=abc123';
const _credentials = SiapCredentials(username: 'user', password: 'pw');

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  group('SiapSsoAuthenticator', () {
    test('completes the 5-step flow and returns the access token', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final url = request.url.toString();
        if (url.endsWith('/auth/login') && request.method == 'GET') {
          return http.Response('"$_ssoUrl"', 200);
        }
        if (url == _ssoUrl) {
          return http.Response(
            '<meta name="csrf-token" content="csrf-1">',
            200,
            headers: {
              'set-cookie': 'sess=s1; Path=/; Expires=Wed, 21 Oct 2026',
            },
          );
        }
        if (request.method == 'POST') {
          return _json({
            'data': {'redirect_uri': 'https://account.kemnaker.go.id/cb'},
          });
        }
        if (url == 'https://account.kemnaker.go.id/cb') {
          return http.Response(
            '',
            302,
            headers: {'location': 'https://monev.example/cb?code=the-code'},
          );
        }
        return _json({'access_token': 'token-1'});
      });

      final token = await SiapSsoAuthenticator(client: client)
          .login(_credentials);

      expect(token, 'token-1');
      expect(requests, hasLength(5));
      final post = requests[2];
      expect(post.headers['X-CSRF-TOKEN'], 'csrf-1');
      expect(post.headers['Cookie'], 'sess=s1');
      expect(jsonDecode(post.body), {'username': 'user', 'password': 'pw'});
      expect(requests.last.url.queryParameters, {
        'code': 'the-code',
        'state': 'abc123',
      });
    });

    test('throws SsoFlowException when the CSRF token is missing', () async {
      final client = MockClient((request) async {
        if (request.url.toString() == _ssoUrl) {
          return http.Response('<html></html>', 200);
        }
        return http.Response('"$_ssoUrl"', 200);
      });

      await expectLater(
        SiapSsoAuthenticator(client: client).login(_credentials),
        throwsA(isA<SsoFlowException>().having((e) => e.step, 'step', 2)),
      );
    });

    test('throws AuthCredentialsException when login is rejected', () async {
      final client = MockClient((request) async {
        if (request.method == 'POST') {
          return _json({'message': 'bad creds'}, 422);
        }
        if (request.url.toString() == _ssoUrl) {
          return http.Response('<meta name="csrf-token" content="c">', 200);
        }
        return http.Response('"$_ssoUrl"', 200);
      });

      await expectLater(
        SiapSsoAuthenticator(client: client).login(_credentials),
        throwsA(isA<AuthCredentialsException>()),
      );
    });

    test('reads the token nested under data', () async {
      final client = _flowClient(
        callback: (_) => _json({
          'data': {'access_token': 'nested'},
        }),
      );

      final token = await SiapSsoAuthenticator(client: client)
          .login(_credentials);

      expect(token, 'nested');
    });

    test('throws SsoFlowException when login returns a server error', () async {
      final client = _flowClient(login: (_) => _json({}, 500));

      await expectLater(
        SiapSsoAuthenticator(client: client).login(_credentials),
        throwsA(isA<SsoFlowException>().having((e) => e.step, 'step', 3)),
      );
    });

    test('throws SsoFlowException when the callback fails', () async {
      final client = _flowClient(callback: (_) => _json({}, 500));

      await expectLater(
        SiapSsoAuthenticator(client: client).login(_credentials),
        throwsA(isA<SsoFlowException>().having((e) => e.step, 'step', 5)),
      );
    });

    test(
      'throws SsoFlowException when the callback body is not JSON',
      () async {
        final client = _flowClient(callback: (_) => http.Response('nope', 200));

        await expectLater(
          SiapSsoAuthenticator(client: client).login(_credentials),
          throwsA(isA<SsoFlowException>().having((e) => e.step, 'step', 5)),
        );
      },
    );
  });
}

MockClient _flowClient({
  http.Response Function(http.Request)? login,
  http.Response Function(http.Request)? callback,
}) {
  return MockClient((request) async {
    final url = request.url.toString();
    if (url.endsWith('/auth/login') && request.method == 'GET') {
      return http.Response('"$_ssoUrl"', 200);
    }
    if (url == _ssoUrl) {
      return http.Response('<meta name="csrf-token" content="c">', 200);
    }
    if (request.method == 'POST') {
      return login?.call(request) ??
          _json({
            'data': {'redirect_uri': 'https://monev.example/cb?code=x'},
          });
    }
    return callback!(request);
  });
}
