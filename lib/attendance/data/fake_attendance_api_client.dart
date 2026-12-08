import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/location_provider.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';

final class FakeAttendanceApiClient implements AttendanceApiClient {
  new({
    AttendanceRecord? initialRecord,
    this.fetchErrorToThrow,
    this.submitErrorToThrow,
    this.dryRun = false,
  }) : record =
           initialRecord ??
           const AttendanceRecord(status: AttendanceStatus.notCheckedIn);

  AttendanceRecord record;
  Exception? fetchErrorToThrow;
  Exception? submitErrorToThrow;
  bool dryRun;
  int fetchCount = 0;
  int checkInCount = 0;
  LocationSnapshot? lastLocation;
  AttendanceLogContent? lastLogContent;

  @override
  Future<AttendanceRecord> fetchTodayStatus({required DateTime now}) async {
    fetchCount += 1;
    final error = fetchErrorToThrow;
    if (error != null) throw error;
    return record;
  }

  @override
  Future<AttendanceRecord> submitCheckIn({
    required DateTime now,
    LocationSnapshot? location,
    AttendanceLogContent? logContent,
  }) async {
    checkInCount += 1;
    lastLocation = location;
    lastLogContent = logContent;
    final error = submitErrorToThrow;
    if (error != null) throw error;
    if (dryRun) {
      return AttendanceRecord(
        status: AttendanceStatus.notCheckedIn,
        checkedInAt: now,
        isDryRun: true,
      );
    }
    return record = AttendanceRecord(
      status: AttendanceStatus.checkedIn,
      checkedInAt: now,
    );
  }
}
