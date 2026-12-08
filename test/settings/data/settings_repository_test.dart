import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:auto_attendance/settings/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAttendanceScheduler extends Mock implements AttendanceScheduler;

class _MockProfileApiClient extends Mock implements ProfileApiClient;

void main() {
  group('SettingsRepository', () {
    late FakeScheduleConfigStore scheduleStore;
    late FakeProfileSettingsStore profileStore;
    late _MockAttendanceScheduler scheduler;
    late FakeNotificationPermissionRequester permissionRequester;
    late FakeBatteryOptimizationLauncher batteryLauncher;
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('settings_repo_test_');
      scheduleStore = FakeScheduleConfigStore();
      profileStore = FakeProfileSettingsStore(
        initialSettings: const SeededProfileSettings(
          companyLatitude: -6.2,
          companyLongitude: 106.8,
          companyLocation: 'Initial Office',
          offDays: {DateTime.saturday, DateTime.sunday},
        ),
      );
      scheduler = _MockAttendanceScheduler();
      when(() => scheduler.syncSchedule(enabled: any(named: 'enabled')))
          .thenAnswer((_) async {});
      permissionRequester = FakeNotificationPermissionRequester();
      batteryLauncher = FakeBatteryOptimizationLauncher();
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('loadSettings merges schedule config and profile settings', () async {
      final repo = SettingsRepository(
        scheduleConfigStore: scheduleStore,
        profileSettingsStore: profileStore,
        attendanceScheduler: scheduler,
        notificationPermissionRequester: permissionRequester,
        batteryOptimizationLauncher: batteryLauncher,
      );

      final snapshot = await repo.loadSettings();

      expect(snapshot.config, const ScheduleConfig());
      expect(snapshot.locationLabel, 'Initial Office');
      expect(snapshot.latitude, -6.2);
      expect(snapshot.longitude, 106.8);

      await profileStore.saveSettings(
        const SeededProfileSettings(
          offDays: {DateTime.monday},
          offDaysCustomized: true,
        ),
      );
      final customized = await repo.loadSettings();
      expect(customized.config.offDays, {DateTime.monday});
    });

    test('saveScheduleConfig persists config, syncs scheduler, '
        'and updates offDays', () async {
      final repo = SettingsRepository(
        scheduleConfigStore: scheduleStore,
        profileSettingsStore: profileStore,
        attendanceScheduler: scheduler,
        notificationPermissionRequester: permissionRequester,
        batteryOptimizationLauncher: batteryLauncher,
      );
      const updated = ScheduleConfig(
        enabled: false,
        reminderStartTime: ClockTime(hour: 15, minute: 0),
        autoAbsentDeadline: ClockTime(hour: 21, minute: 0),
        offDays: {DateTime.sunday},
        checkNationalHolidays: false,
      );

      await repo.saveScheduleConfig(updated);

      expect(await scheduleStore.loadConfig(), updated);
      verify(() => scheduler.syncSchedule(enabled: false)).called(1);
      final savedProfile = await profileStore.readSettings();
      expect(savedProfile?.offDays, {DateTime.sunday});
      expect(savedProfile?.offDaysCustomized, isTrue);
    });

    test(
      'saveLocation marks locationCustomized and updates SavedLocationProvider',
      () async {
        final savedLocation = SavedLocationProvider(
          storageFile: File('${tempDir.path}/saved_location.json'),
        );
        final repo = SettingsRepository(
          scheduleConfigStore: scheduleStore,
          profileSettingsStore: profileStore,
          attendanceScheduler: scheduler,
          notificationPermissionRequester: permissionRequester,
          batteryOptimizationLauncher: batteryLauncher,
          savedLocationProvider: savedLocation,
        );

        await repo.saveLocation(
          label: 'Custom Campus',
          latitude: -7.25,
          longitude: 112.75,
        );

        final profile = await profileStore.readSettings();
        expect(profile?.companyLocation, 'Custom Campus');
        expect(profile?.companyLatitude, -7.25);
        expect(profile?.companyLongitude, 112.75);
        expect(profile?.locationCustomized, isTrue);
        final loc = await savedLocation.currentLocation();
        expect(loc?.latitude, -7.25);
        expect(loc?.longitude, 112.75);
      },
    );

    test('resetToCompanyLocation fetches profile, clears customized flag, '
        'and updates SavedLocationProvider', () async {
      final apiClient = _MockProfileApiClient();
      when(apiClient.fetchProfile).thenAnswer(
        (_) async => const ParticipantProfile(
          companyLatitude: -6.2356,
          companyLongitude: 106.8295,
          companyAddress: 'Kemnaker Jakarta',
          offDays: ['Saturday', 'Sunday'],
        ),
      );
      final savedLocation = SavedLocationProvider(
        storageFile: File('${tempDir.path}/saved_location.json'),
      );
      await profileStore.saveSettings(
        const SeededProfileSettings(
          companyLatitude: -7,
          companyLongitude: 110,
          companyLocation: 'Overridden',
          locationCustomized: true,
        ),
      );
      final repo = SettingsRepository(
        scheduleConfigStore: scheduleStore,
        profileSettingsStore: profileStore,
        attendanceScheduler: scheduler,
        notificationPermissionRequester: permissionRequester,
        batteryOptimizationLauncher: batteryLauncher,
        savedLocationProvider: savedLocation,
        profileApiClient: apiClient,
      );

      final reset = await repo.resetToCompanyLocation();

      expect(reset.locationLabel, 'Kemnaker Jakarta');
      expect(reset.latitude, -6.2356);
      expect(reset.longitude, 106.8295);
      final profile = await profileStore.readSettings();
      expect(profile?.locationCustomized, isFalse);
      final loc = await savedLocation.currentLocation();
      expect(loc?.latitude, -6.2356);
      expect(loc?.longitude, 106.8295);
    });

    test(
      'requests notification permission and opens battery settings',
      () async {
        final repo = SettingsRepository(
          scheduleConfigStore: scheduleStore,
          profileSettingsStore: profileStore,
          attendanceScheduler: scheduler,
          notificationPermissionRequester: permissionRequester,
          batteryOptimizationLauncher: batteryLauncher,
        );

        expect(await repo.requestNotificationPermission(), isTrue);
        expect(permissionRequester.requestCount, 1);

        expect(await repo.openBatteryOptimizationSettings(), isTrue);
        expect(batteryLauncher.openCount, 1);
      },
    );
  });
}
