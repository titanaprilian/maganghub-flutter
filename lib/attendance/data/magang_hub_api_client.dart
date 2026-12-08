import 'dart:convert';

import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/auth_exceptions.dart';
import 'package:auto_attendance/attendance/data/cookie_session.dart';
import 'package:auto_attendance/attendance/data/credential_store.dart';
import 'package:auto_attendance/attendance/data/location_provider.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:auto_attendance/attendance/data/siap_authenticator.dart';
import 'package:http/http.dart' as http;

const _maxPages = 50;

final class MagangHubApiClient
    implements AttendanceApiClient, ProfileApiClient, HolidayApiClient {
  new({
    required http.Client client,
    required this._authenticator,
    required CredentialStore credentialStore,
    required this._logContent,
    this.apiBase = 'https://monev-api.maganghub.kemnaker.go.id/api/v1',
  }) : _session = CookieSession(client),
       _store = credentialStore;

  final String apiBase;
  final CookieSession _session;
  final SiapAuthenticator _authenticator;
  final CredentialStore _store;
  final AttendanceLogContent Function(DateTime date) _logContent;
  List<Holiday>? _holidays;

  @override
  Future<ParticipantProfile> fetchProfile() async {
    final body = await _getJson('/users/me');
    return ParticipantProfile.fromJson(body);
  }

  @override
  Future<List<Holiday>> fetchNationalHolidays({bool refresh = false}) async {
    final cached = _holidays;
    if (cached != null && !refresh) return cached;
    final rows = await _paginate('/holidays', (row) => row);
    return _holidays = [
      for (final row in rows)
        if (_isNational(row))
          Holiday(
            date: row['date'] as String? ?? '',
            name: row['name'] as String? ?? '',
          ),
    ];
  }

  @override
  Future<AttendanceRecord> fetchTodayStatus({required DateTime now}) async {
    final today = _formatDate(now);
    final rows = await _paginate('/daily-logs', (row) => row);
    for (final row in rows) {
      if (row['date'] == today) {
        final clockIn = row['clock_in'];
        return AttendanceRecord(
          status: AttendanceStatus.checkedIn,
          checkedInAt: clockIn is String ? DateTime.tryParse(clockIn) : null,
        );
      }
    }
    return const AttendanceRecord(status: AttendanceStatus.notCheckedIn);
  }

  /// Builds the exact request body [submitCheckIn] would send.
  Future<CheckInPayload> buildCheckInPayload({
    required DateTime now,
    LocationSnapshot? location,
    AttendanceLogContent? logContent,
  }) async {
    final profile = await fetchProfile();
    final latitude = location?.latitude ?? profile.companyLatitude;
    final longitude = location?.longitude ?? profile.companyLongitude;
    if (latitude == null || longitude == null) {
      throw const MagangHubApiException(
        message: 'No coordinates available for check-in.',
      );
    }
    return CheckInPayload(
      date: _formatDate(now),
      latitude: latitude,
      longitude: longitude,
      location: profile.companyAddress,
      content: logContent ?? _logContent(now),
    );
  }

  @override
  Future<AttendanceRecord> submitCheckIn({
    required DateTime now,
    LocationSnapshot? location,
    AttendanceLogContent? logContent,
  }) async {
    final payload = await buildCheckInPayload(
      now: now,
      location: location,
      logContent: logContent,
    );
    final response = await _authorized(
      'POST',
      '/attendances/with-daily-log',
      body: jsonEncode(payload.toJson()),
    );
    // 409 means today is already checked in, which is the goal state.
    if (response.statusCode != 409) _ensureSuccess(response);
    return AttendanceRecord(
      status: AttendanceStatus.checkedIn,
      checkedInAt: now,
    );
  }

  Future<List<T>> _paginate<T>(
    String path,
    T Function(Map<String, dynamic> row) parse,
  ) async {
    final result = <T>[];
    Object? previousFirstId;
    for (var page = 1; page <= _maxPages; page++) {
      final body = await _getJson(path, query: {'page': '$page'});
      final data = body['data'];
      final rows = data is List
          ? data.whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];
      if (rows.isEmpty) break;
      final firstId = rows.first['id'] ?? rows.first['date'];
      if (firstId != null && firstId == previousFirstId) break;
      previousFirstId = firstId;
      result.addAll(rows.map(parse));
      final total = body['total'];
      if (total is int && result.length >= total) break;
    }
    return result;
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    Map<String, String>? query,
  }) async {
    final response = await _authorized('GET', path, query: query);
    _ensureSuccess(response);
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw MagangHubApiException(
        message: 'Unexpected response shape for $path.',
        statusCode: response.statusCode,
      );
    }
    return decoded;
  }

  Future<http.Response> _authorized(
    String method,
    String path, {
    Map<String, String>? query,
    String? body,
  }) async {
    Future<http.Response> send(String token) => _session.send(
      method,
      Uri.parse('$apiBase$path').replace(queryParameters: query),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        'Origin': 'https://monev.maganghub.kemnaker.go.id',
        'Referer': 'https://monev.maganghub.kemnaker.go.id/',
      },
      body: body,
    );

    final cached = await _store.readAccessToken();
    final response = await send(cached ?? await _login());
    if (response.statusCode != 401) return response;
    return await send(await _login());
  }

  Future<String> _login() async {
    final credentials = await _store.readCredentials();
    if (credentials == null || await _store.readAuthRequiresReLogin()) {
      throw const AuthCredentialsException();
    }
    try {
      final token = await _authenticator.login(credentials);
      await _store.writeAccessToken(token);
      return token;
    } on AuthCredentialsException {
      await _store.writeAccessToken(null);
      await _store.writeAuthRequiresReLogin(value: true);
      rethrow;
    }
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MagangHubApiException(
        message: 'Request failed.',
        statusCode: response.statusCode,
      );
    }
  }
}

bool _isNational(Map<String, dynamic> row) {
  final scope = row['scope'] as String?;
  final kind = row['type'] as String?;
  final label = (scope != null && scope.isNotEmpty) ? scope : kind;
  return label?.toUpperCase() == 'NATIONAL';
}

String _formatDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
