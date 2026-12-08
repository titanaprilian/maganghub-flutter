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
  });
}
