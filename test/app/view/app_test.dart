import 'package:auto_attendance/app/app.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('App', () {
    testWidgets('renders AttendancePage', (tester) async {
      final repository = AttendanceRepository(
        apiClient: FakeAttendanceApiClient(),
        clock: FakeClock(),
      );
      await tester.pumpWidget(App(attendanceRepository: repository));
      expect(find.byType(AttendancePage), findsOneWidget);
    });
  });
}
