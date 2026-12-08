import 'package:auto_attendance/attendance/data/location_provider.dart';
import 'package:flutter/foundation.dart';

enum AttendanceStatus { unknown, checkedIn, notCheckedIn }

@immutable
final class AttendanceRecord {
  const new({required this.status, this.checkedInAt});

  final AttendanceStatus status;
  final DateTime? checkedInAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttendanceRecord &&
          other.status == status &&
          other.checkedInAt == checkedInAt;

  @override
  int get hashCode => Object.hash(status, checkedInAt);
}

abstract interface class AttendanceApiClient {
  Future<AttendanceRecord> fetchTodayStatus({required DateTime now});

  Future<AttendanceRecord> submitCheckIn({
    required DateTime now,
    LocationSnapshot? location,
  });
}
