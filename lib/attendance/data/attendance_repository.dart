import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/clock.dart';

class AttendanceRepository {
  const new({required this._apiClient, required this._clock});

  final AttendanceApiClient _apiClient;
  final Clock _clock;

  Future<AttendanceRecord> fetchTodayStatus() {
    return _apiClient.fetchTodayStatus(now: _clock.now());
  }
}
