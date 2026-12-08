import 'package:auto_attendance/app/app.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

void main() {
  patrolTest('launches development app with fake attendance API', ($) async {
    final repository = AttendanceRepository(
      apiClient: FakeAttendanceApiClient(),
      clock: FakeClock(),
    );

    await $.pumpWidgetAndSettle(App(attendanceRepository: repository));

    expect($('Auto Attendance'), findsOneWidget);
    expect($('Ready'), findsOneWidget);
  });
}
