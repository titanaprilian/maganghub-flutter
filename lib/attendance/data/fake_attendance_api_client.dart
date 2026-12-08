import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/location_provider.dart';

final class FakeAttendanceApiClient implements AttendanceApiClient {
  new({AttendanceRecord? initialRecord})
    : _record =
          initialRecord ??
          const AttendanceRecord(status: AttendanceStatus.notCheckedIn);

  AttendanceRecord _record;
  int fetchCount = 0;
  int checkInCount = 0;

  @override
  Future<AttendanceRecord> fetchTodayStatus({required DateTime now}) async {
    fetchCount += 1;
    return _record;
  }

  @override
  Future<AttendanceRecord> submitCheckIn({
    required DateTime now,
    LocationSnapshot? location,
  }) async {
    checkInCount += 1;
    return _record = AttendanceRecord(
      status: AttendanceStatus.checkedIn,
      checkedInAt: now,
    );
  }
}
