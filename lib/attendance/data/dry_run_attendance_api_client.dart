import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/location_provider.dart';
import 'package:auto_attendance/attendance/data/magang_hub_api_client.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';

/// Staging decorator: real reads, but never sends the check-in POST.
final class DryRunAttendanceApiClient implements AttendanceApiClient {
  new(this._inner);

  final MagangHubApiClient _inner;

  /// The payload the last [submitCheckIn] would have sent.
  CheckInPayload? lastPayload;

  @override
  Future<AttendanceRecord> fetchTodayStatus({required DateTime now}) =>
      _inner.fetchTodayStatus(now: now);

  @override
  Future<AttendanceRecord> submitCheckIn({
    required DateTime now,
    LocationSnapshot? location,
    AttendanceLogContent? logContent,
  }) async {
    lastPayload = await _inner.buildCheckInPayload(
      now: now,
      location: location,
      logContent: logContent,
    );
    return AttendanceRecord(
      status: AttendanceStatus.notCheckedIn,
      checkedInAt: now,
      isDryRun: true,
    );
  }
}
