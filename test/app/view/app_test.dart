import 'dart:async';

import 'package:auto_attendance/app/app.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository;

void main() {
  group('App', () {
    testWidgets('renders AuthUnknown loading state then LoginPage', (
      tester,
    ) async {
      final repository = AttendanceRepository(
        apiClient: FakeAttendanceApiClient(),
        clock: FakeClock(),
      );
      final authRepository = _MockAuthRepository();
      final completer = Completer<AuthSessionStatus>();
      when(authRepository.checkSession).thenAnswer((_) => completer.future);

      await tester.pumpWidget(
        App(attendanceRepository: repository, authRepository: authRepository),
      );
      expect(find.text('Checking SIAPkerja session...'), findsOneWidget);

      completer.complete(const AuthSessionUnauthenticated());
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

    testWidgets(
      'renders AttendancePage when already authenticated and logs out',
      (tester) async {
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
        await tester.tap(find.byKey(const Key('attendance_logout_button')));
        await tester.pumpAndSettle();

        expect(find.byType(LoginPage), findsOneWidget);
      },
    );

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

    testWidgets('renders error banner on LoginPage when checkSession fails', (
      tester,
    ) async {
      final repository = AttendanceRepository(
        apiClient: FakeAttendanceApiClient(),
        clock: FakeClock(),
      );
      final authRepository = FakeAuthRepository(
        checkSessionError: Exception('offline'),
      );

      await tester.pumpWidget(
        App(attendanceRepository: repository, authRepository: authRepository),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byKey(const Key('login_error_banner')), findsOneWidget);
    });

    testWidgets('switches between Dashboard, Logbook, and Settings tabs', (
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

      await tester.tap(find.byKey(const Key('nav_logbook_tab')));
      await tester.pumpAndSettle();
      expect(find.text('No logbook entries yet'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_settings_tab')));
      await tester.pumpAndSettle();
      expect(find.text('Background auto-absent'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_dashboard_tab')));
      await tester.pumpAndSettle();
      expect(find.byType(AttendancePage), findsOneWidget);
    });
  });
}
