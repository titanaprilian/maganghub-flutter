import 'package:auto_attendance/attendance/data/location_provider.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:flutter/foundation.dart';

enum AttendanceStatus { unknown, checkedIn, notCheckedIn }

@immutable
final class AttendanceRecord {
  const new({required this.status, this.checkedInAt, this.isDryRun = false});

  final AttendanceStatus status;
  final DateTime? checkedInAt;
  final bool isDryRun;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttendanceRecord &&
          other.status == status &&
          other.checkedInAt == checkedInAt &&
          other.isDryRun == isDryRun;

  @override
  int get hashCode => Object.hash(status, checkedInAt, isDryRun);
}

abstract interface class AttendanceApiClient {
  Future<AttendanceRecord> fetchTodayStatus({required DateTime now});

  Future<AttendanceRecord> submitCheckIn({
    required DateTime now,
    LocationSnapshot? location,
    AttendanceLogContent? logContent,
  });
}
