import 'package:auto_attendance/app/app.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patrol/patrol.dart';

void main() {
  patrolTest('launches development app, signs in, and shows attendance', (
    $,
  ) async {
    final repository = AttendanceRepository(
      apiClient: FakeAttendanceApiClient(),
      clock: FakeClock(),
    );
    final authRepository = FakeAuthRepository();

    await $.pumpWidgetAndSettle(
      App(attendanceRepository: repository, authRepository: authRepository),
    );

    expect($('Sign in to SIAPkerja'), findsOneWidget);

    await $(const Key('login_username_field')).enterText('intern@example.com');
    await $(const Key('login_password_field')).enterText('dev-password');
    await $(const Key('login_submit_button')).tap();
    await $.pumpAndSettle();

    expect($('Auto Attendance'), findsOneWidget);
    expect($('Ready'), findsOneWidget);
  });
}
