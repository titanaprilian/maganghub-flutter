import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

enum _TickOutcome {
  notCheckedIn,
  checkedIn,
  transientFetchError,
  authFetchError,
}

enum _SubmitOutcome {
  success,
  dryRun,
  transientError,
  authError,
  conflict409,
}

final class _ScriptedAttendanceApiClient implements AttendanceApiClient {
  _ScriptedAttendanceApiClient({
    required List<_TickOutcome> fetchOutcomes,
    _SubmitOutcome submitOutcome = _SubmitOutcome.success,
  }) : _fetchOutcomes = fetchOutcomes,
       _submitOutcome = submitOutcome;

  final List<_TickOutcome> _fetchOutcomes;
  final _SubmitOutcome _submitOutcome;

  var _fetchIndex = 0;
  var fetchCalls = 0;
  var submitCalls = 0;
  var confirmedSubmits = 0;
  var _serverCheckedIn = false;

  @override
  Future<AttendanceRecord> fetchTodayStatus({required DateTime now}) async {
    fetchCalls += 1;
    final outcome = _fetchOutcomes[_fetchIndex++];
    if (outcome == _TickOutcome.transientFetchError) {
      throw const MagangHubApiException(
        statusCode: 503,
        message: 'Transient fetch error',
      );
    }
    if (outcome == _TickOutcome.authFetchError) {
      throw const AuthCredentialsException('Session expired');
    }
    if (outcome == _TickOutcome.checkedIn || _serverCheckedIn) {
      _serverCheckedIn = true;
      return AttendanceRecord(
        status: AttendanceStatus.checkedIn,
        checkedInAt: now,
      );
    }
    return const AttendanceRecord(status: AttendanceStatus.notCheckedIn);
  }

  @override
  Future<AttendanceRecord> submitCheckIn({
    required DateTime now,
    LocationSnapshot? location,
    AttendanceLogContent? logContent,
  }) async {
    submitCalls += 1;
    switch (_submitOutcome) {
      case _SubmitOutcome.success:
        _serverCheckedIn = true;
        confirmedSubmits += 1;
        return AttendanceRecord(
          status: AttendanceStatus.checkedIn,
          checkedInAt: now,
        );
      case _SubmitOutcome.dryRun:
        return AttendanceRecord(
          status: AttendanceStatus.notCheckedIn,
          checkedInAt: now,
          isDryRun: true,
        );
      case _SubmitOutcome.transientError:
        throw const MagangHubApiException(
          statusCode: 500,
          message: 'Transient submit error',
        );
      case _SubmitOutcome.authError:
        throw const AuthCredentialsException('Session expired on submit');
      case _SubmitOutcome.conflict409:
        _serverCheckedIn = true;
        confirmedSubmits += 1;
        throw const MagangHubApiException(
          statusCode: 409,
          message: 'Already checked in',
        );
    }
  }
}

DateTime _wib(int year, int month, int day, int hour, [int minute = 0]) {
  return DateTime.utc(
    year,
    month,
    day,
    hour,
    minute,
  ).subtract(const Duration(hours: 7));
}

Future<FakeLogbookPoolRepository> _seededLogbookPool(Clock clock) async {
  final pool = FakeLogbookPoolRepository(clock: clock);
  await pool.addEntry(
    activityLog: 'Activity one',
    lessonLearned: 'Lesson one',
    obstacles: 'None',
  );
  await pool.addEntry(
    activityLog: 'Activity two',
    lessonLearned: 'Lesson two',
    obstacles: 'None',
  );
  return pool;
}

Future<int> _totalPoolRotations(LogbookPoolRepository pool) async {
  final entries = await pool.loadEntries();
  return entries.fold<int>(0, (sum, entry) => sum + entry.usedCount);
}

List<List<_TickOutcome>> _allFetchSequences(int maxLength) {
  final results = <List<_TickOutcome>>[];
  void generate(List<_TickOutcome> current, int targetLength) {
    if (current.length == targetLength) {
      results.add(List<_TickOutcome>.of(current));
      return;
    }
    for (final outcome in _TickOutcome.values) {
      current.add(outcome);
      generate(current, targetLength);
      current.removeLast();
    }
  }

  for (var len = 1; len <= maxLength; len++) {
    generate(<_TickOutcome>[], len);
  }
  return results;
}

void main() {
  test(
    'AttendanceService upholds all 7 invariants across exhaustive 3-tick '
    'sequences (slot_16 -> slot_17 -> deadline)',
    () async {
      final sequences = _allFetchSequences(3);
      expect(sequences.length, equals(84));

      // Monday 2026-06-01 in WIB: 16:00, 17:00, 23:30.
      final slotTimes = [
        _wib(2026, 6, 1, 16),
        _wib(2026, 6, 1, 17),
        _wib(2026, 6, 1, 23, 30),
      ];

      for (final sequence in sequences) {
        final clock = FakeClock(slotTimes.first);
        final apiClient = _ScriptedAttendanceApiClient(fetchOutcomes: sequence);
        final notifier = FakeAttendanceNotifier();
        final pool = await _seededLogbookPool(clock);
        final stateStore = FakeDailyCheckStateStore();
        final service = AttendanceService(
          clock: clock,
          apiClient: apiClient,
          locationProvider: FakeLocationProvider(
            location: const LocationSnapshot(
              latitude: -6.2,
              longitude: 106.8,
              accuracyMeters: 10,
            ),
          ),
          notifier: notifier,
          holidayProvider: FakeHolidayProvider(),
          logbookPool: pool,
          stateStore: stateStore,
        );

        var checkedInObserved = false;
        var authHalted = false;
        var apiCallsAtAuthHalt = 0;

        for (var i = 0; i < sequence.length; i++) {
          clock.currentTime = slotTimes[i];
          final notificationsBefore = notifier.sentNotifications.length;
          final outcome = sequence[i];

          await service.runScheduledCheck();

          if (authHalted) {
            expect(
              apiClient.fetchCalls + apiClient.submitCalls,
              equals(apiCallsAtAuthHalt),
              reason:
                  'AuthFailureHaltsRetries violated in $sequence at step $i',
            );
          }

          if (checkedInObserved) {
            final newReminders = notifier.sentNotifications
                .skip(notificationsBefore)
                .where((n) => n.title.contains('Pengingat'));
            expect(
              newReminders,
              isEmpty,
              reason:
                  'NoReminderAfterCheckIn violated in $sequence at step $i',
            );
          }

          if (i < 2) {
            expect(
              apiClient.submitCalls,
              equals(0),
              reason:
                  'NoSubmitBeforeDeadline violated in $sequence at step $i',
            );
          }

          if (!authHalted && outcome == _TickOutcome.authFetchError) {
            authHalted = true;
            apiCallsAtAuthHalt = apiClient.fetchCalls + apiClient.submitCalls;
            expect(await stateStore.isAuthReLoginRequired(), isTrue);
          } else if (!authHalted && outcome == _TickOutcome.checkedIn) {
            checkedInObserved = true;
          }
        }

        expect(
          apiClient.confirmedSubmits,
          lessThanOrEqualTo(1),
          reason: 'AtMostOneSubmitPerDay violated in $sequence',
        );
        expect(
          await _totalPoolRotations(pool),
          equals(apiClient.confirmedSubmits),
          reason: 'PoolPointerMonotonicOnConfirmedSubmit violated in $sequence',
        );
      }
    },
  );

  test(
    'NoSubmitOnOffDayOrHoliday and NoSubmitBeforeDeadline hold across all '
    'WIB slots',
    () async {
      // Test weekly off-day (Saturday 2026-06-06) and holiday (Monday 2026-06-01).
      final scenarios = [
        (date: (2026, 6, 6), holiday: false),
        (date: (2026, 6, 1), holiday: true),
      ];
      final times = [(15, 45), (16, 0), (16, 15), (17, 0), (23, 30), (23, 45)];

      for (final scenario in scenarios) {
        final (year, month, day) = scenario.date;
        final clock = FakeClock(_wib(year, month, day, 15, 45));
        final apiClient = FakeAttendanceApiClient();
        final notifier = FakeAttendanceNotifier();
        final pool = await _seededLogbookPool(clock);
        final holidayProvider = FakeHolidayProvider(
          holidays: scenario.holiday
              ? const [Holiday(date: '2026-06-01', name: 'Test Holiday')]
              : const [],
        );
        final service = AttendanceService(
          clock: clock,
          apiClient: apiClient,
          locationProvider: FakeLocationProvider(),
          notifier: notifier,
          holidayProvider: holidayProvider,
          logbookPool: pool,
          stateStore: FakeDailyCheckStateStore(),
        );

        for (final (hour, minute) in times) {
          clock.currentTime = _wib(year, month, day, hour, minute);
          await service.runScheduledCheck();
          expect(apiClient.checkInCount, equals(0));
          expect(notifier.sentNotifications, isEmpty);
          expect(await _totalPoolRotations(pool), equals(0));
        }
      }
    },
  );

  test(
    'AtMostOneReminderPerSlot holds across 15-min ticks in 16:00 and 17:00',
    () async {
      final clock = FakeClock(_wib(2026, 6, 1, 16));
      final apiClient = FakeAttendanceApiClient();
      final notifier = FakeAttendanceNotifier();
      final pool = await _seededLogbookPool(clock);
      final service = AttendanceService(
        clock: clock,
        apiClient: apiClient,
        locationProvider: FakeLocationProvider(),
        notifier: notifier,
        holidayProvider: FakeHolidayProvider(),
        logbookPool: pool,
        stateStore: FakeDailyCheckStateStore(),
      );

      final fifteenMinTicks = [
        (16, 0),
        (16, 15),
        (16, 30),
        (16, 45),
        (17, 0),
        (17, 15),
        (17, 30),
        (17, 45),
      ];

      for (final (hour, minute) in fifteenMinTicks) {
        clock.currentTime = _wib(2026, 6, 1, hour, minute);
        await service.runScheduledCheck();
      }

      expect(apiClient.checkInCount, equals(0));
      expect(notifier.sentNotifications.length, equals(2));
      expect(await _totalPoolRotations(pool), equals(0));
    },
  );

  test(
    'AtMostOneSubmitPerDay and PoolPointerMonotonicOnConfirmedSubmit across '
    'all submit outcomes and retried ticks',
    () async {
      for (final submitOutcome in _SubmitOutcome.values) {
        final clock = FakeClock(_wib(2026, 6, 1, 23, 30));
        final apiClient = _ScriptedAttendanceApiClient(
          fetchOutcomes: [
            _TickOutcome.notCheckedIn,
            _TickOutcome.notCheckedIn,
          ],
          submitOutcome: submitOutcome,
        );
        final pool = await _seededLogbookPool(clock);
        final stateStore = FakeDailyCheckStateStore();
        final service = AttendanceService(
          clock: clock,
          apiClient: apiClient,
          locationProvider: FakeLocationProvider(),
          notifier: FakeAttendanceNotifier(),
          holidayProvider: FakeHolidayProvider(),
          logbookPool: pool,
          stateStore: stateStore,
        );

        await service.runScheduledCheck();

        // Second tick at 23:45 (retry or duplicate WorkManager execution).
        clock.currentTime = _wib(2026, 6, 1, 23, 45);
        await service.runScheduledCheck();

        final expectedConfirmed = switch (submitOutcome) {
          _SubmitOutcome.success || _SubmitOutcome.conflict409 => 1,
          _SubmitOutcome.dryRun ||
          _SubmitOutcome.transientError ||
          _SubmitOutcome.authError => 0,
        };

        expect(
          apiClient.confirmedSubmits,
          equals(expectedConfirmed),
          reason: 'Unexpected confirmedSubmits for $submitOutcome',
        );
        expect(
          await _totalPoolRotations(pool),
          equals(expectedConfirmed),
          reason: 'Pool pointer mismatch for $submitOutcome',
        );
        if (submitOutcome == _SubmitOutcome.authError) {
          expect(await stateStore.isAuthReLoginRequired(), isTrue);
          expect(apiClient.fetchCalls, equals(1));
        }
      }
    },
  );

  test(
    'AuthFailureHaltsRetries resumes only after credentials are updated',
    () async {
      final clock = FakeClock(_wib(2026, 6, 1, 16));
      final apiClient = _ScriptedAttendanceApiClient(
        fetchOutcomes: [
          _TickOutcome.authFetchError,
          _TickOutcome.notCheckedIn,
        ],
      );
      final pool = await _seededLogbookPool(clock);
      final stateStore = FakeDailyCheckStateStore();
      final notifier = FakeAttendanceNotifier();
      final service = AttendanceService(
        clock: clock,
        apiClient: apiClient,
        locationProvider: FakeLocationProvider(),
        notifier: notifier,
        holidayProvider: FakeHolidayProvider(),
        logbookPool: pool,
        stateStore: stateStore,
      );

      // Tick 1 hits auth error.
      await service.runScheduledCheck();
      expect(apiClient.fetchCalls, equals(1));
      expect(await stateStore.isAuthReLoginRequired(), isTrue);

      // Ticks 2 & 3 must make zero API calls while authReLoginRequired is true.
      clock.currentTime = _wib(2026, 6, 1, 17);
      await service.runScheduledCheck();
      clock.currentTime = _wib(2026, 6, 1, 23, 30);
      await service.runScheduledCheck();
      expect(apiClient.fetchCalls, equals(1));
      expect(apiClient.submitCalls, equals(0));

      // User updates credentials -> next tick resumes normal operation.
      await stateStore.setAuthReLoginRequired(false);
      await service.runScheduledCheck();
      expect(apiClient.fetchCalls, equals(2));
      expect(apiClient.submitCalls, equals(1));
      expect(await _totalPoolRotations(pool), equals(1));
    },
  );
}
