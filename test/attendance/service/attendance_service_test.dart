import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AttendanceService', () {
    late FakeClock clock;
    late FakeAttendanceApiClient apiClient;
    late FakeLocationProvider locationProvider;
    late FakeAttendanceNotifier notifier;
    late FakeHolidayProvider holidayProvider;
    late FakeLogbookPoolRepository logbookPool;
    late FakeDailyCheckStateStore stateStore;

    // 2026-06-01 is a Monday. 09:00 UTC == 16:00 WIB.
    DateTime wib(int year, int month, int day, int hour, [int minute = 0]) {
      return DateTime.utc(
        year,
        month,
        day,
        hour,
        minute,
      ).subtract(const Duration(hours: 7));
    }

    AttendanceService buildService({
      ScheduleConfig config = const ScheduleConfig(),
    }) {
      return AttendanceService(
        clock: clock,
        apiClient: apiClient,
        locationProvider: locationProvider,
        notifier: notifier,
        holidayProvider: holidayProvider,
        logbookPool: logbookPool,
        stateStore: stateStore,
        config: config,
      );
    }

    setUp(() {
      clock = FakeClock(wib(2026, 6, 1, 16));
      apiClient = FakeAttendanceApiClient();
      locationProvider = FakeLocationProvider(
        location: const LocationSnapshot(
          latitude: -6.2,
          longitude: 106.8,
          accuracyMeters: 12,
        ),
      );
      notifier = FakeAttendanceNotifier();
      holidayProvider = FakeHolidayProvider();
      logbookPool = FakeLogbookPoolRepository();
      stateStore = FakeDailyCheckStateStore();
    });

    test('returns true silently when disabled', () async {
      clock.currentTime = wib(2026, 6, 1, 23, 30);
      final service = buildService(
        config: const ScheduleConfig(enabled: false),
      );

      expect(await service.runScheduledCheck(), isTrue);
      expect(apiClient.fetchCount, equals(0));
      expect(apiClient.checkInCount, equals(0));
      expect(notifier.sentNotifications, isEmpty);
    });

    test('returns true silently when authRequiresReLogin is true', () async {
      await stateStore.setAuthReLoginRequired(true);
      clock.currentTime = wib(2026, 6, 1, 23, 30);
      final service = buildService();

      expect(await service.runScheduledCheck(), isTrue);
      expect(apiClient.fetchCount, equals(0));
      expect(apiClient.checkInCount, equals(0));
      expect(notifier.sentNotifications, isEmpty);
    });

    test('skips weekly off-day silently in WIB', () async {
      // 2026-06-06 is Saturday in WIB (Friday 17:00+ UTC).
      clock.currentTime = wib(2026, 6, 6, 16, 30);
      final service = buildService();

      expect(await service.runScheduledCheck(), isTrue);
      expect(apiClient.fetchCount, equals(0));
      expect(notifier.sentNotifications, isEmpty);

      final dayState = await stateStore.loadDay('2026-06-06');
      expect(dayState.history.single.outcome, equals(CheckRunOutcome.skipped));
    });

    test('skips silently before reminderStartTime (16:00 WIB)', () async {
      clock.currentTime = wib(2026, 6, 1, 15, 59);
      final service = buildService();

      expect(await service.runScheduledCheck(), isTrue);
      expect(apiClient.fetchCount, equals(0));
      expect(notifier.sentNotifications, isEmpty);
    });

    test('skips silently when already checked in', () async {
      apiClient.record = AttendanceRecord(
        status: AttendanceStatus.checkedIn,
        checkedInAt: wib(2026, 6, 1, 8, 30),
      );
      final service = buildService();

      expect(await service.runScheduledCheck(), isTrue);
      expect(apiClient.fetchCount, equals(1));
      expect(apiClient.checkInCount, equals(0));
      expect(notifier.sentNotifications, isEmpty);

      final dayState = await stateStore.loadDay('2026-06-01');
      expect(dayState.history.single.outcome, equals(CheckRunOutcome.skipped));
    });

    test('skips national holiday silently', () async {
      holidayProvider.holidays = const [
        Holiday(date: '2026-06-01', name: 'Hari Lahir Pancasila'),
      ];
      final service = buildService();

      expect(await service.runScheduledCheck(), isTrue);
      expect(holidayProvider.fetchCount, equals(1));
      expect(apiClient.checkInCount, equals(0));
      expect(notifier.sentNotifications, isEmpty);

      final dayState = await stateStore.loadDay('2026-06-01');
      expect(dayState.history.single.outcome, equals(CheckRunOutcome.skipped));
    });

    test('fails open when holiday provider throws', () async {
      holidayProvider.errorToThrow = const MagangHubApiException(
        message: 'holiday API timeout',
      );
      final service = buildService();

      expect(await service.runScheduledCheck(), isTrue);
      expect(notifier.sentNotifications, hasLength(1));
      expect(
        notifier.sentNotifications.single.body,
        equals(
          'Belum absen MagangHub hari ini — '
          'auto-absen akan berjalan pukul 23:30',
        ),
      );
    });

    test('skips holiday query when checkNationalHolidays is false', () async {
      holidayProvider.holidays = const [
        Holiday(date: '2026-06-01', name: 'Hari Lahir Pancasila'),
      ];
      final service = buildService(
        config: const ScheduleConfig(checkNationalHolidays: false),
      );

      expect(await service.runScheduledCheck(), isTrue);
      expect(holidayProvider.fetchCount, equals(0));
      expect(notifier.sentNotifications, hasLength(1));
    });

    test(
      'sends hourly reminder at 16:00, deduplicates at 16:15, '
      'sends next at 17:00, and stops after manual check-in at 17:20',
      () async {
        final service = buildService();

        // 16:00 -> sends reminder
        clock.currentTime = wib(2026, 6, 1, 16);
        expect(await service.runScheduledCheck(), isTrue);
        expect(notifier.sentNotifications, hasLength(1));
        expect(
          notifier.sentNotifications.last.body,
          equals(
            'Belum absen MagangHub hari ini — '
            'auto-absen akan berjalan pukul 23:30',
          ),
        );

        // 16:15 -> deduplicated
        clock.currentTime = wib(2026, 6, 1, 16, 15);
        expect(await service.runScheduledCheck(), isTrue);
        expect(notifier.sentNotifications, hasLength(1));

        // 17:00 -> next hourly reminder
        clock.currentTime = wib(2026, 6, 1, 17);
        expect(await service.runScheduledCheck(), isTrue);
        expect(notifier.sentNotifications, hasLength(2));

        // 17:20 -> user checks in manually
        apiClient.record = AttendanceRecord(
          status: AttendanceStatus.checkedIn,
          checkedInAt: wib(2026, 6, 1, 17, 20),
        );

        // 18:00 -> no reminder
        clock.currentTime = wib(2026, 6, 1, 18);
        expect(await service.runScheduledCheck(), isTrue);
        expect(notifier.sentNotifications, hasLength(2));
      },
    );

    test(
      'auto-submits at 23:30 WIB, advances pool, and notifies confirmation',
      () async {
        final entry1 = await logbookPool.addEntry(
          activityLog: 'Implemented feature A',
          lessonLearned: 'Learned X',
          obstacles: 'None',
        );
        final entry2 = await logbookPool.addEntry(
          activityLog: 'Implemented feature B',
          lessonLearned: 'Learned Y',
          obstacles: 'None',
        );

        clock.currentTime = wib(2026, 6, 1, 23, 30);
        final service = buildService();

        expect(await service.runScheduledCheck(), isTrue);
        expect(apiClient.checkInCount, equals(1));
        expect(apiClient.lastLocation, equals(locationProvider.location));
        expect(
          apiClient.lastLogContent?.activityLog,
          equals(entry1.activityLog),
        );
        expect((await logbookPool.peekNext())?.id, equals(entry2.id));
        expect(notifier.sentNotifications, hasLength(1));

        final dayState = await stateStore.loadDay('2026-06-01');
        expect(dayState.autoSubmittedAt, equals(clock.currentTime));
        expect(
          dayState.history.single.outcome,
          equals(CheckRunOutcome.submitted),
        );
      },
    );

    test(
      'treats 409 conflict on submitCheckIn as idempotent success',
      () async {
        await logbookPool.addEntry(
          activityLog: 'Activity 1',
          lessonLearned: 'Lesson 1',
          obstacles: 'None',
        );
        await logbookPool.addEntry(
          activityLog: 'Activity 2',
          lessonLearned: 'Lesson 2',
          obstacles: 'None',
        );
        apiClient.submitErrorToThrow = const MagangHubApiException(
          message: 'Already checked in',
          statusCode: 409,
        );
        clock.currentTime = wib(2026, 6, 1, 23, 30);
        final service = buildService();

        expect(await service.runScheduledCheck(), isTrue);
        expect(
          (await logbookPool.peekNext())?.activityLog,
          equals('Activity 2'),
        );
        expect(notifier.sentNotifications, hasLength(1));
      },
    );

    test(
      'includes subtle wrap-around notice when logbook pool cycles',
      () async {
        await logbookPool.addEntry(
          activityLog: 'Only entry',
          lessonLearned: 'Lesson',
          obstacles: 'None',
        );
        clock.currentTime = wib(2026, 6, 1, 23, 30);
        final service = buildService();

        expect(await service.runScheduledCheck(), isTrue);
        expect(notifier.sentNotifications, hasLength(1));
        expect(
          notifier.sentNotifications.single.body.toLowerCase(),
          contains('cycle'),
        );
      },
    );

    test(
      'notifies error and skips submit when logbook pool is empty at deadline',
      () async {
        clock.currentTime = wib(2026, 6, 1, 23, 30);
        final service = buildService();

        expect(await service.runScheduledCheck(), isTrue);
        expect(apiClient.checkInCount, equals(0));
        expect(notifier.sentNotifications, hasLength(1));
        expect(
          notifier.sentNotifications.single.body,
          equals('Logbook pool empty — cannot auto-submit'),
        );

        final dayState = await stateStore.loadDay('2026-06-01');
        expect(dayState.history.single.outcome, equals(CheckRunOutcome.error));
      },
    );

    test('does not advance logbook pool on dry-run', () async {
      final entry = await logbookPool.addEntry(
        activityLog: 'Dry run activity',
        lessonLearned: 'Lesson',
        obstacles: 'None',
      );
      apiClient.dryRun = true;
      clock.currentTime = wib(2026, 6, 1, 23, 30);
      final service = buildService();

      expect(await service.runScheduledCheck(), isTrue);
      expect(apiClient.checkInCount, equals(1));
      expect((await logbookPool.peekNext())?.id, equals(entry.id));

      final dayState = await stateStore.loadDay('2026-06-01');
      expect(dayState.history.single.outcome, equals(CheckRunOutcome.dryRun));
    });

    test(
      'returns false and does not advance logbook cursor on transient error',
      () async {
        final entry = await logbookPool.addEntry(
          activityLog: 'Activity',
          lessonLearned: 'Lesson',
          obstacles: 'None',
        );
        apiClient.submitErrorToThrow = const MagangHubApiException(
          message: 'Internal server error',
          statusCode: 500,
        );
        clock.currentTime = wib(2026, 6, 1, 23, 30);
        final service = buildService();

        expect(await service.runScheduledCheck(), isFalse);
        expect((await logbookPool.peekNext())?.id, equals(entry.id));

        final dayState = await stateStore.loadDay('2026-06-01');
        expect(dayState.history.single.outcome, equals(CheckRunOutcome.error));
      },
    );

    test('returns false on transient fetchTodayStatus error', () async {
      apiClient.fetchErrorToThrow = const MagangHubApiException(
        message: 'Gateway timeout',
        statusCode: 504,
      );
      final service = buildService();

      expect(await service.runScheduledCheck(), isFalse);
      expect(notifier.sentNotifications, isEmpty);
    });

    test(
      'pauses retries and notifies high-priority on AuthCredentialsException',
      () async {
        apiClient.fetchErrorToThrow = const AuthCredentialsException();
        final service = buildService();

        expect(await service.runScheduledCheck(), isTrue);
        expect(await stateStore.isAuthReLoginRequired(), isTrue);
        expect(notifier.detailedNotifications, hasLength(1));
        expect(notifier.detailedNotifications.single.highPriority, isTrue);

        // Subsequent check skips silently without hitting the API again.
        apiClient.fetchErrorToThrow = null;
        expect(await service.runScheduledCheck(), isTrue);
        expect(apiClient.fetchCount, equals(1));
      },
    );

    test(
      'handles AuthCredentialsException and generic errors on submitCheckIn',
      () async {
        final entry = await logbookPool.addEntry(
          activityLog: 'Activity',
          lessonLearned: 'Lesson',
          obstacles: 'None',
        );
        clock.currentTime = wib(2026, 6, 1, 23, 30);
        final service = buildService();

        // Generic transient exception returns false without advancing cursor.
        apiClient.submitErrorToThrow = const SsoFlowException(
          step: 2,
          message: 'Temporary SSO failure',
        );
        expect(await service.runScheduledCheck(), isFalse);
        expect((await logbookPool.peekNext())?.id, equals(entry.id));

        // AuthCredentialsException pauses retries and notifies high-priority.
        apiClient.submitErrorToThrow = const AuthCredentialsException();
        expect(await service.runScheduledCheck(), isTrue);
        expect(await stateStore.isAuthReLoginRequired(), isTrue);
        expect(notifier.detailedNotifications.single.highPriority, isTrue);
      },
    );
  });
}
