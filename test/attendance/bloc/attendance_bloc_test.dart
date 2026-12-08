import 'package:auto_attendance/attendance/attendance.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAttendanceRepository extends Mock implements AttendanceRepository;

void main() {
  group('AttendanceBloc', () {
    late AttendanceRepository repository;

    setUp(() {
      repository = _MockAttendanceRepository();
    });

    test('initial state is AttendanceState with initial status', () {
      final bloc = AttendanceBloc(repository: repository);
      expect(bloc.state, equals(const AttendanceState()));
      expect(bloc.state.hashCode, equals(const AttendanceState().hashCode));
    });

    blocTest<AttendanceBloc, AttendanceState>(
      'emits loading then loaded when fetchTodayStatus succeeds',
      setUp: () {
        when(() => repository.fetchTodayStatus()).thenAnswer(
          (_) async =>
              const AttendanceRecord(status: AttendanceStatus.notCheckedIn),
        );
      },
      build: () => AttendanceBloc(repository: repository),
      act: (bloc) => bloc.add(const AttendanceStatusRequested()),
      expect: () => const <AttendanceState>[
        AttendanceState(viewStatus: AttendanceViewStatus.loading),
        AttendanceState(
          viewStatus: AttendanceViewStatus.loaded,
          record: AttendanceRecord(status: AttendanceStatus.notCheckedIn),
        ),
      ],
    );

    blocTest<AttendanceBloc, AttendanceState>(
      'emits loading then failure when fetchTodayStatus throws',
      setUp: () {
        when(() => repository.fetchTodayStatus())
            .thenThrow(Exception('network disabled'));
      },
      build: () => AttendanceBloc(repository: repository),
      act: (bloc) => bloc.add(const AttendanceStatusRequested()),
      expect: () => const <AttendanceState>[
        AttendanceState(viewStatus: AttendanceViewStatus.loading),
        AttendanceState(viewStatus: AttendanceViewStatus.failure),
      ],
    );

    test('AttendanceState compares recentHistory element-by-element', () {
      final a = AttendanceState(
        recentHistory: [
          CheckRunLogEntry(
            timestamp: DateTime.utc(2026, 3, 2, 1),
            outcome: CheckRunOutcome.skipped,
          ),
        ],
      );
      final b = AttendanceState(
        recentHistory: [
          CheckRunLogEntry(
            timestamp: DateTime.utc(2026, 3, 2, 2),
            outcome: CheckRunOutcome.reminded,
          ),
        ],
      );
      expect(a == b, isFalse);
      expect(a == a.copyWith(), isTrue);
    });
  });
}
