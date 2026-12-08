import 'package:auto_attendance/app/app.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:auto_attendance/bootstrap.dart';

Future<void> main() async {
  final attendanceRepository = AttendanceRepository(
    apiClient: FakeAttendanceApiClient(),
    clock: FakeClock(),
  );
  final authRepository = FakeAuthRepository();
  await bootstrap(
    () => App(
      attendanceRepository: attendanceRepository,
      authRepository: authRepository,
    ),
  );
}
