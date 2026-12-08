import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScheduleConfig', () {
    test('serializes and deserializes with value equality', () {
      const config = ScheduleConfig(
        enabled: false,
        reminderStartTime: ClockTime(hour: 15, minute: 30),
        reminderIntervalMinutes: 45,
        autoAbsentDeadline: ClockTime(hour: 22, minute: 15),
        offDays: {DateTime.friday, DateTime.saturday},
        checkNationalHolidays: false,
        batteryHelperDismissed: true,
      );

      final roundTripped = ScheduleConfig.fromJson(config.toJson());
      expect(roundTripped, config);
      expect(roundTripped.hashCode, config.hashCode);
    });

    test('validates reminderStartTime < autoAbsentDeadline', () {
      const valid = ScheduleConfig();
      const equalTimes = ScheduleConfig(
        autoAbsentDeadline: ClockTime(hour: 16, minute: 0),
      );
      const inverted = ScheduleConfig(
        reminderStartTime: ClockTime(hour: 23, minute: 45),
      );

      expect(valid.isValidTimeWindow, isTrue);
      expect(equalTimes.isValidTimeWindow, isFalse);
      expect(inverted.isValidTimeWindow, isFalse);
    });
  });

  group('FileScheduleConfigStore', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('schedule_config_test_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('returns default ScheduleConfig when file does not exist', () async {
      final store = FileScheduleConfigStore(
        storageFile: File('${tempDir.path}/schedule_config.json'),
      );

      expect(await store.loadConfig(), const ScheduleConfig());
    });

    test('persists and reloads ScheduleConfig atomically', () async {
      final file = File('${tempDir.path}/nested/schedule_config.json');
      final store = FileScheduleConfigStore(storageFile: file);
      const updated = ScheduleConfig(
        enabled: false,
        reminderStartTime: ClockTime(hour: 17, minute: 15),
        autoAbsentDeadline: ClockTime(hour: 22, minute: 45),
        offDays: {DateTime.sunday},
        checkNationalHolidays: false,
        batteryHelperDismissed: true,
      );

      await store.saveConfig(updated);

      expect(file.existsSync(), isTrue);
      expect(await store.loadConfig(), updated);
    });
  });

  group('FakeScheduleConfigStore', () {
    test('stores and returns updated config in memory', () async {
      final store = FakeScheduleConfigStore();
      const next = ScheduleConfig(
        reminderStartTime: ClockTime(hour: 14, minute: 0),
      );

      await store.saveConfig(next);
      expect(await store.loadConfig(), next);
    });
  });
}
