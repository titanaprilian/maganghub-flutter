import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/attendance_notifier.dart';
import 'package:auto_attendance/attendance/data/clock.dart';
import 'package:auto_attendance/attendance/data/location_provider.dart';

class AttendanceService {
  const new({
    required this.clock,
    required this.apiClient,
    required this.locationProvider,
    required this.notifier,
  });

  final Clock clock;
  final AttendanceApiClient apiClient;
  final LocationProvider locationProvider;
  final AttendanceNotifier notifier;

  Future<bool> runScheduledCheck() async {
    return true;
  }
}
