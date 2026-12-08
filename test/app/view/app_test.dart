import 'package:auto_attendance/app/app.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('App', () {
    testWidgets('renders LoginPage on first launch when unauthenticated', (
      tester,
    ) async {
      final repository = AttendanceRepository(
        apiClient: FakeAttendanceApiClient(),
        clock: FakeClock(),
      );
      final authRepository = FakeAuthRepository();

      await tester.pumpWidget(
        App(attendanceRepository: repository, authRepository: authRepository),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text('Sign in to SIAPkerja'), findsOneWidget);
    });

    testWidgets('navigates to AttendancePage after signing in', (tester) async {
      final repository = AttendanceRepository(
        apiClient: FakeAttendanceApiClient(),
        clock: FakeClock(),
      );
      final authRepository = FakeAuthRepository();

      await tester.pumpWidget(
        App(attendanceRepository: repository, authRepository: authRepository),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_username_field')),
        'intern@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'secret',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byType(AttendancePage), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
    });

    testWidgets('renders AttendancePage when already authenticated', (
      tester,
    ) async {
      final repository = AttendanceRepository(
        apiClient: FakeAttendanceApiClient(),
        clock: FakeClock(),
      );
      final authRepository = FakeAuthRepository(isAuthenticated: true);

      await tester.pumpWidget(
        App(attendanceRepository: repository, authRepository: authRepository),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AttendancePage), findsOneWidget);
    });

    testWidgets('renders re-login banner when session requires re-login', (
      tester,
    ) async {
      final repository = AttendanceRepository(
        apiClient: FakeAttendanceApiClient(),
        clock: FakeClock(),
      );
      final authRepository = FakeAuthRepository(requiresReLogin: true);

      await tester.pumpWidget(
        App(attendanceRepository: repository, authRepository: authRepository),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byKey(const Key('login_relogin_banner')), findsOneWidget);
    });
  });
}
