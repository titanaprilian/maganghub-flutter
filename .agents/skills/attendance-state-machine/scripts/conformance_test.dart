import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Outcome { notCheckedIn, checkedIn, failure }

final class _ScriptedApiClient implements AttendanceApiClient {
  _ScriptedApiClient(this._outcomes);

  final List<_Outcome> _outcomes;
  var _index = 0;

  @override
  Future<AttendanceRecord> fetchTodayStatus({required DateTime now}) async {
    final outcome = _outcomes[_index++];
    return switch (outcome) {
      _Outcome.notCheckedIn => const AttendanceRecord(
        status: AttendanceStatus.notCheckedIn,
      ),
      _Outcome.checkedIn => AttendanceRecord(
        status: AttendanceStatus.checkedIn,
        checkedInAt: now,
      ),
      _Outcome.failure => throw Exception('scripted failure'),
    };
  }

  @override
  Future<AttendanceRecord> submitCheckIn({
    required DateTime now,
    LocationSnapshot? location,
    AttendanceLogContent? logContent,
  }) {
    throw UnimplementedError();
  }
}

List<List<_Outcome>> _allSequences(int maxLength) {
  final results = <List<_Outcome>>[];
  void generate(List<_Outcome> current, int targetLength) {
    if (current.length == targetLength) {
      results.add(List<_Outcome>.of(current));
      return;
    }
    for (final outcome in _Outcome.values) {
      current.add(outcome);
      generate(current, targetLength);
      current.removeLast();
    }
  }

  for (var len = 1; len <= maxLength; len++) {
    generate(<_Outcome>[], len);
  }
  return results;
}

void main() {
  test(
    'AttendanceBloc upholds state-machine invariants across all 39 outcome '
    'sequences up to length 3',
    () async {
      final sequences = _allSequences(3);
      expect(sequences.length, equals(39));

      for (final sequence in sequences) {
        final bloc = AttendanceBloc(
          repository: AttendanceRepository(
            apiClient: _ScriptedApiClient(sequence),
            clock: FakeClock(DateTime.utc(2026, 6, 1, 8)),
          ),
        );

        final emitted = <AttendanceState>[];
        final sub = bloc.stream.listen(emitted.add);

        for (var i = 0; i < sequence.length; i++) {
          bloc.add(const AttendanceStatusRequested());
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await sub.cancel();
        await bloc.close();

        // Every dispatched request must produce exactly two emissions:
        // loading followed by loaded or failure.
        expect(
          emitted.length,
          equals(sequence.length * 2),
          reason:
              'Sequence $sequence emitted ${emitted.length} states instead of '
              '${sequence.length * 2}',
        );

        var hasLoadedOnce = false;
        for (var i = 0; i < sequence.length; i++) {
          final loadingState = emitted[i * 2];
          final terminalState = emitted[i * 2 + 1];
          final outcome = sequence[i];

          expect(
            loadingState.viewStatus,
            equals(AttendanceViewStatus.loading),
            reason: 'Step $i of $sequence skipped loading state',
          );
          if (hasLoadedOnce) {
            expect(
              loadingState.record.status,
              isNot(AttendanceStatus.unknown),
              reason: 'Step $i of $sequence lost loaded record during loading',
            );
          }

          if (outcome == _Outcome.failure) {
            expect(
              terminalState.viewStatus,
              equals(AttendanceViewStatus.failure),
              reason: 'Step $i of $sequence did not emit failure',
            );
            if (hasLoadedOnce) {
              expect(
                terminalState.record.status,
                isNot(AttendanceStatus.unknown),
                reason: 'Step $i of $sequence lost loaded record on failure',
              );
            }
          } else {
            hasLoadedOnce = true;
            expect(
              terminalState.viewStatus,
              equals(AttendanceViewStatus.loaded),
              reason: 'Step $i of $sequence did not emit loaded',
            );
            expect(
              terminalState.record.status,
              isNot(AttendanceStatus.unknown),
              reason: 'Step $i of $sequence emitted loaded with unknown status',
            );
          }
        }
      }
    },
  );
}
