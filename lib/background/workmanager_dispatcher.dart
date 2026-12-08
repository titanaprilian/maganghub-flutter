import 'package:auto_attendance/attendance/attendance.dart';
import 'package:workmanager/workmanager.dart';

const attendanceCheckTaskName = 'auto_attendance.scheduled_check';

AttendanceService buildBackgroundAttendanceService() {
  return AttendanceService(
    clock: FakeClock(),
    apiClient: FakeAttendanceApiClient(),
    locationProvider: FakeLocationProvider(),
    notifier: FakeAttendanceNotifier(),
    holidayProvider: FakeHolidayProvider(),
    logbookPool: FakeLogbookPoolRepository(),
    stateStore: FakeDailyCheckStateStore(),
  );
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) {
    final service = buildBackgroundAttendanceService();
    return service.runScheduledCheck();
  });
}
