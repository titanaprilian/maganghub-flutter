import 'package:auto_attendance/attendance/attendance.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/helpers.dart';

class _MockAttendanceBloc extends MockBloc<AttendanceEvent, AttendanceState>
    implements AttendanceBloc;

void main() {
  group('AttendancePage', () {
    testWidgets('renders AttendanceView with repository from context', (
      tester,
    ) async {
      final repository = AttendanceRepository(
        apiClient: FakeAttendanceApiClient(),
        clock: FakeClock(),
      );

      await tester.pumpApp(
        RepositoryProvider<AttendanceRepository>.value(
          value: repository,
          child: const AttendancePage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AttendanceView), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
    });
  });

  group('AttendanceView', () {
    late AttendanceBloc bloc;

    setUp(() {
      bloc = _MockAttendanceBloc();
    });

    testWidgets('renders Idle label when status is initial', (tester) async {
      when(() => bloc.state).thenReturn(const AttendanceState());

      await tester.pumpApp(
        BlocProvider<AttendanceBloc>.value(
          value: bloc,
          child: const AttendanceView(),
        ),
      );

      expect(find.text('Auto Attendance'), findsOneWidget);
      expect(find.byKey(const Key('attendance_status_text')), findsOneWidget);
      expect(find.text('Idle'), findsOneWidget);
    });

    testWidgets('renders Ready label when status is loaded', (tester) async {
      when(() => bloc.state).thenReturn(
        const AttendanceState(viewStatus: AttendanceViewStatus.loaded),
      );

      await tester.pumpApp(
        BlocProvider<AttendanceBloc>.value(
          value: bloc,
          child: const AttendanceView(),
        ),
      );

      expect(find.text('Ready'), findsOneWidget);
    });

    testWidgets('renders Error label when status is failure', (tester) async {
      when(() => bloc.state).thenReturn(
        const AttendanceState(viewStatus: AttendanceViewStatus.failure),
      );

      await tester.pumpApp(
        BlocProvider<AttendanceBloc>.value(
          value: bloc,
          child: const AttendanceView(),
        ),
      );

      expect(find.text('Error'), findsOneWidget);
    });

    testWidgets('renders schedule, next logbook entry, and run history', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(
        AttendanceState(
          viewStatus: AttendanceViewStatus.loaded,
          record: AttendanceRecord(
            status: AttendanceStatus.checkedIn,
            checkedInAt: DateTime.utc(2026, 3, 2, 1, 5),
          ),
          scheduleConfig: const ScheduleConfig(
            reminderStartTime: ClockTime(hour: 15, minute: 30),
            autoAbsentDeadline: ClockTime(hour: 22, minute: 45),
          ),
          nextLogbookEntry: const LogbookEntry(
            id: 'entry-1',
            activityLog: 'Implemented dashboard cards',
            lessonLearned: 'Bloc state composition',
            obstacles: 'None',
          ),
          recentHistory: [
            CheckRunLogEntry(
              timestamp: DateTime.utc(2026, 3, 2, 9),
              outcome: CheckRunOutcome.reminded,
              message: 'Reminder sent',
            ),
          ],
        ),
      );

      await tester.pumpApp(
        BlocProvider<AttendanceBloc>.value(
          value: bloc,
          child: const AttendanceView(),
        ),
      );

      expect(find.text('Checked in at 08:05 WIB'), findsOneWidget);
      expect(
        find.text('Reminders from 15:30 WIB, deadline 22:45 WIB'),
        findsOneWidget,
      );
      expect(find.text('Implemented dashboard cards'), findsOneWidget);
      expect(find.text('Reminded · 16:00 WIB'), findsOneWidget);
      expect(find.text('Reminder sent'), findsOneWidget);
    });

    testWidgets(
      'renders paused schedule, all outcome types, and dispatches refresh',
      (tester) async {
        when(() => bloc.state).thenReturn(
          AttendanceState(
            viewStatus: AttendanceViewStatus.loaded,
            record: const AttendanceRecord(
              status: AttendanceStatus.notCheckedIn,
            ),
            scheduleConfig: const ScheduleConfig(enabled: false),
            recentHistory: [
              CheckRunLogEntry(
                timestamp: DateTime.utc(2026, 3, 2, 1),
                outcome: CheckRunOutcome.skipped,
                message: 'Off day',
              ),
              CheckRunLogEntry(
                timestamp: DateTime.utc(2026, 3, 2, 2),
                outcome: CheckRunOutcome.submitted,
                message: 'Submitted',
              ),
              CheckRunLogEntry(
                timestamp: DateTime.utc(2026, 3, 2, 3),
                outcome: CheckRunOutcome.dryRun,
                message: 'Dry run',
              ),
              CheckRunLogEntry(
                timestamp: DateTime.utc(2026, 3, 2, 4),
                outcome: CheckRunOutcome.error,
                message: 'Failed',
              ),
            ],
          ),
        );

        await tester.pumpApp(
          BlocProvider<AttendanceBloc>.value(
            value: bloc,
            child: const AttendanceView(),
          ),
        );

        expect(find.text('Background auto-absent is paused'), findsOneWidget);
        expect(find.text('Skipped · 08:00 WIB'), findsOneWidget);
        expect(find.text('Submitted · 09:00 WIB'), findsOneWidget);
        expect(find.text('Dry run · 10:00 WIB'), findsOneWidget);
        expect(find.text('Error · 11:00 WIB'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dashboard_check_now_button')));
        verify(() => bloc.add(const AttendanceStatusRequested())).called(1);
      },
    );
  });
}
