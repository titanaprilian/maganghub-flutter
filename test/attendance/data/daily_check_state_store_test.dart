import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScheduleConfig', () {
    test('has expected defaults', () {
      const config = ScheduleConfig();

      expect(config.enabled, isTrue);
      expect(
        config.reminderStartTime,
        equals(const ClockTime(hour: 16, minute: 0)),
      );
      expect(config.reminderIntervalMinutes, equals(60));
      expect(
        config.autoAbsentDeadline,
        equals(const ClockTime(hour: 23, minute: 30)),
      );
      expect(
        config.offDays,
        equals(const {DateTime.saturday, DateTime.sunday}),
      );
      expect(config.checkNationalHolidays, isTrue);
    });

    test('ClockTime supports comparison and value equality', () {
      const earlier = ClockTime(hour: 16, minute: 0);
      // Non-const instance exercises value-equality branch beyond identical().
      // ignore: prefer_const_constructors
      final same = ClockTime(hour: 16, minute: 0);
      const later = ClockTime(hour: 23, minute: 30);

      expect(earlier, equals(same));
      expect(earlier, isNot(equals(later)));
      expect(earlier.hashCode, equals(same.hashCode));
      expect(earlier.compareTo(later), isNegative);
      expect(later.compareTo(earlier), isPositive);
    });

    test('parses offDays from ParticipantProfile day names', () {
      expect(
        ScheduleConfig.parseOffDays(const ['Saturday', 'Sunday']),
        equals({DateTime.saturday, DateTime.sunday}),
      );
      expect(
        ScheduleConfig.parseOffDays(const ['Sabtu', 'Minggu', 'Jumat']),
        equals({DateTime.friday, DateTime.saturday, DateTime.sunday}),
      );
    });
  });

  group('DailyCheckStateStore contract', () {
    _runContractTests(
      name: 'FakeDailyCheckStateStore',
      createStore: FakeDailyCheckStateStore.new,
    );

    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'daily_check_state_test_',
      );
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    _runContractTests(
      name: 'FileDailyCheckStateStore',
      createStore: () => FileDailyCheckStateStore(
        storageFile: File('${tempDir.path}/daily_check_state.json'),
      ),
    );

    test('FileDailyCheckStateStore persists across instances', () async {
      final file = File('${tempDir.path}/daily_check_state.json');
      final writer = FileDailyCheckStateStore(storageFile: file);
      final ts = DateTime.utc(2026, 6, 1, 9);

      await writer.setAuthReLoginRequired(true);
      await writer.saveDay(
        DailyCheckState(
          date: '2026-06-01',
          lastRemindedSlot: 960,
          autoSubmittedAt: ts,
          history: [
            CheckRunLogEntry(
              timestamp: ts,
              outcome: CheckRunOutcome.submitted,
              message: 'Auto-submitted',
            ),
          ],
        ),
      );

      final reader = FileDailyCheckStateStore(storageFile: file);
      expect(await reader.isAuthReLoginRequired(), isTrue);
      final day = await reader.loadDay('2026-06-01');
      expect(day.lastRemindedSlot, equals(960));
      expect(day.autoSubmittedAt, equals(ts));
      expect(day.history, hasLength(1));
      expect(day.history.single.outcome, equals(CheckRunOutcome.submitted));
    });

    test('CheckRunLogEntry supports equality and unknown outcome fallback', () {
      final ts = DateTime.utc(2026, 6, 1, 9);
      final a = CheckRunLogEntry(
        timestamp: ts,
        outcome: CheckRunOutcome.reminded,
        message: 'Slot 16:00',
      );
      final b = CheckRunLogEntry(
        timestamp: ts,
        outcome: CheckRunOutcome.reminded,
        message: 'Slot 16:00',
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));

      final parsed = CheckRunLogEntry.fromJson({
        'timestamp': ts.toIso8601String(),
        'outcome': 'unknown_value',
      });
      expect(parsed.outcome, equals(CheckRunOutcome.error));
    });
  });
}

void _runContractTests({
  required String name,
  required DailyCheckStateStore Function() createStore,
}) {
  group(name, () {
    late DailyCheckStateStore store;

    setUp(() {
      store = createStore();
    });

    test('defaults authRequiresReLogin to false and empty day state', () async {
      expect(await store.isAuthReLoginRequired(), isFalse);
      final day = await store.loadDay('2026-06-01');
      expect(day.date, equals('2026-06-01'));
      expect(day.lastRemindedSlot, isNull);
      expect(day.autoSubmittedAt, isNull);
      expect(day.history, isEmpty);
    });

    test('saves and loads day state independently by WIB date', () async {
      final ts = DateTime.utc(2026, 6, 1, 9);
      await store.saveDay(
        DailyCheckState(
          date: '2026-06-01',
          lastRemindedSlot: 960,
          history: [
            CheckRunLogEntry(
              timestamp: ts,
              outcome: CheckRunOutcome.reminded,
              message: 'Slot 16:00',
            ),
          ],
        ),
      );

      final june1 = await store.loadDay('2026-06-01');
      final june2 = await store.loadDay('2026-06-02');
      expect(june1.lastRemindedSlot, equals(960));
      expect(june1.history, hasLength(1));
      expect(june2.lastRemindedSlot, isNull);
      expect(june2.history, isEmpty);

      await store.saveDay(
        DailyCheckState(
          date: '2026-06-02',
          lastRemindedSlot: 1020,
          history: [
            CheckRunLogEntry(
              timestamp: ts,
              outcome: CheckRunOutcome.reminded,
              message: 'Slot 17:00',
            ),
          ],
        ),
      );
      expect(
        (await store.loadDay('2026-06-02')).lastRemindedSlot,
        equals(1020),
      );
      expect((await store.loadDay('2026-06-01')).lastRemindedSlot, equals(960));
    });
  });
}
