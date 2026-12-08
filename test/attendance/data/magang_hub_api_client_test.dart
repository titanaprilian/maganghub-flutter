import 'dart:convert';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthenticator extends Mock implements SiapAuthenticator;

const _credentials = SiapCredentials(username: 'user', password: 'pw');
AttendanceLogContent _buildContent(String text) => AttendanceLogContent(
  activityLog: text,
  lessonLearned: 'les',
  obstacles: 'obs',
);
final _now = DateTime(2026, 3, 4, 8);

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Map<String, dynamic> _profile() => {
  'data': {
    'internship_location_latitude': '-6.2',
    'internship_location_longitude': 106.8,
    'internship_company_address': 'Jl. Merdeka',
    'off_days': ['Saturday', 'Sunday'],
  },
};

void main() {
  late _MockAuthenticator authenticator;
  late FakeCredentialStore store;
  late List<http.Request> requests;

  setUpAll(() => registerFallbackValue(_credentials));

  setUp(() {
    authenticator = _MockAuthenticator();
    store = FakeCredentialStore(credentials: _credentials, accessToken: 't0');
    requests = [];
    when(() => authenticator.login(any())).thenAnswer((_) async => 't1');
  });

  MagangHubApiClient build(
    http.Response Function(http.Request request) handler,
  ) => MagangHubApiClient(
    client: MockClient((request) async {
      requests.add(request);
      return handler(request);
    }),
    authenticator: authenticator,
    credentialStore: store,
    logContent: (_) => _buildContent('act'),
  );

  group('auth', () {
    test('re-logs in once on 401 and retries with the new token', () async {
      final client = build(
        (r) => r.headers['Authorization'] == 'Bearer t1'
            ? _json(_profile())
            : _json({'message': 'expired'}, 401),
      );

      final profile = await client.fetchProfile();

      expect(profile.companyAddress, 'Jl. Merdeka');
      expect(requests, hasLength(2));
      expect(store.accessToken, 't1');
      verify(() => authenticator.login(_credentials)).called(1);
    });

    test('flags re-login and throws when credentials are rejected', () async {
      when(() => authenticator.login(any()))
          .thenThrow(const AuthCredentialsException());
      final client = build((_) => _json({}, 401));

      await expectLater(
        client.fetchProfile(),
        throwsA(isA<AuthCredentialsException>()),
      );

      expect(store.authRequiresReLogin, isTrue);
      expect(store.accessToken, isNull);
    });

    test('does not hit SSO while the re-login flag is set', () async {
      store
        ..accessToken = null
        ..authRequiresReLogin = true;
      final client = build((_) => _json(_profile()));

      await expectLater(
        client.fetchProfile(),
        throwsA(isA<AuthCredentialsException>()),
      );

      verifyNever(() => authenticator.login(any()));
      expect(requests, isEmpty);
    });
  });

  group('fetchTodayStatus', () {
    test('finds today across pages', () async {
      final client = build((r) {
        final page = r.url.queryParameters['page'];
        return switch (page) {
          '1' => _json({
            'total': 3,
            'data': [
              {'id': 1, 'date': '2026-03-02'},
            ],
          }),
          '2' => _json({
            'total': 3,
            'data': [
              {'id': 2, 'date': '2026-03-03'},
              {
                'id': 3,
                'date': '2026-03-04',
                'clock_in': '2026-03-04T08:01:00',
              },
            ],
          }),
          _ => _json({'data': <Object>[]}),
        };
      });

      final record = await client.fetchTodayStatus(now: _now);

      expect(record.status, AttendanceStatus.checkedIn);
      expect(record.checkedInAt, DateTime(2026, 3, 4, 8, 1));
    });

    test('reports notCheckedIn when no log matches', () async {
      final client = build(
        (_) => _json({
          'total': 1,
          'data': [
            {'id': 1, 'date': '2026-03-02'},
          ],
        }),
      );

      final record = await client.fetchTodayStatus(now: _now);

      expect(record.status, AttendanceStatus.notCheckedIn);
    });
  });

  test('fetchNationalHolidays keeps NATIONAL rows only and caches', () async {
    final client = build(
      (r) => r.url.queryParameters['page'] == '1'
          ? _json({
              'total': 3,
              'data': [
                {
                  'id': 1,
                  'date': '2026-01-01',
                  'name': 'NY',
                  'scope': 'NATIONAL',
                },
                {
                  'id': 2,
                  'date': '2026-02-01',
                  'name': 'Local',
                  'scope': 'REGIONAL',
                },
                {
                  'id': 3,
                  'date': '2026-03-01',
                  'name': 'Typed',
                  'type': 'national',
                },
              ],
            })
          : _json({'data': <Object>[]}),
    );

    final holidays = await client.fetchNationalHolidays();
    final again = await client.fetchNationalHolidays();

    expect(holidays.map((h) => h.name), ['NY', 'Typed']);
    expect(again, same(holidays));
    expect(requests, hasLength(1));
  });

  group('submitCheckIn', () {
    http.Response handler(http.Request r, int postStatus) =>
        r.method == 'POST' ? _json({}, postStatus) : _json(_profile());

    test('posts the payload and returns checkedIn on 200', () async {
      final client = build((r) => handler(r, 200));

      final record = await client.submitCheckIn(now: _now);

      expect(
        record,
        AttendanceRecord(status: AttendanceStatus.checkedIn, checkedInAt: _now),
      );
      final post = requests.last;
      expect(post.url.path, endsWith('/attendances/with-daily-log'));
      expect(jsonDecode(post.body), {
        'date': '2026-03-04',
        'status': 'PRESENT',
        'latitude': -6.2,
        'longitude': 106.8,
        'location': 'Jl. Merdeka',
        'activity_log': 'act',
        'lesson_learned': 'les',
        'obstacles': 'obs',
      });
    });

    test('treats 409 as already checked in', () async {
      final client = build((r) => handler(r, 409));

      final record = await client.submitCheckIn(now: _now);

      expect(record.status, AttendanceStatus.checkedIn);
    });

    test('throws on other failures', () async {
      final client = build((r) => handler(r, 500));

      await expectLater(
        client.submitCheckIn(now: _now),
        throwsA(isA<MagangHubApiException>()),
      );
    });

    test('prefers device location over company coordinates', () async {
      final client = build((r) => handler(r, 200));

      await client.submitCheckIn(
        now: _now,
        location: const LocationSnapshot(
          latitude: 1,
          longitude: 2,
          accuracyMeters: 5,
        ),
      );

      final body = jsonDecode(requests.last.body) as Map<String, dynamic>;
      expect([body['latitude'], body['longitude']], [1, 2]);
    });
  });

  group('malformed responses', () {
    test('non-list data yields no rows', () async {
      final client = build((_) => _json({'data': 'oops'}));

      final record = await client.fetchTodayStatus(now: _now);

      expect(record.status, AttendanceStatus.notCheckedIn);
    });

    test('non-object body throws MagangHubApiException', () async {
      final client = build((_) => _json(<Object>[]));

      await expectLater(
        client.fetchProfile(),
        throwsA(isA<MagangHubApiException>()),
      );
    });

    test('non-2xx read throws with the status code', () async {
      final client = build((_) => _json({}, 500));

      await expectLater(
        client.fetchProfile(),
        throwsA(
          isA<MagangHubApiException>().having(
            (e) => e.statusCode,
            'statusCode',
            500,
          ),
        ),
      );
    });

    test('missing coordinates throw before any POST', () async {
      final client = build((_) => _json({'data': <String, Object>{}}));

      await expectLater(
        client.submitCheckIn(now: _now),
        throwsA(isA<MagangHubApiException>()),
      );
      expect(requests.where((r) => r.method == 'POST'), isEmpty);
    });
  });

  group('DryRunAttendanceApiClient', () {
    test('builds the payload but skips POST', () async {
      final client = build((r) => _json(_profile()));
      final dryRun = DryRunAttendanceApiClient(client);

      final record = await dryRun.submitCheckIn(now: _now);

      expect(record.isDryRun, isTrue);
      expect(requests.where((r) => r.method == 'POST'), isEmpty);
      expect(dryRun.lastPayload?.toJson()['date'], '2026-03-04');
    });

    test('delegates reads to the real client', () async {
      final client = build((_) => _json({'data': <Object>[]}));

      final record = await DryRunAttendanceApiClient(client)
          .fetchTodayStatus(now: _now);

      expect(record.status, AttendanceStatus.notCheckedIn);
      expect(requests, isNotEmpty);
    });
  });
}
