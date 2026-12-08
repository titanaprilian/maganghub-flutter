import 'package:auto_attendance/attendance/data/location_provider.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:auto_attendance/attendance/data/platform_bridges.dart';
import 'package:auto_attendance/attendance/data/saved_location_provider.dart';
import 'package:auto_attendance/attendance/data/schedule_config.dart';
import 'package:auto_attendance/attendance/data/schedule_config_store.dart';
import 'package:auto_attendance/auth/data/fake_auth_repository.dart';
import 'package:auto_attendance/auth/data/profile_settings_store.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:flutter/foundation.dart';

@immutable
final class SettingsSnapshot {
  const new({
    required this.config,
    required this.locationLabel,
    this.latitude,
    this.longitude,
  });

  final ScheduleConfig config;
  final String locationLabel;
  final double? latitude;
  final double? longitude;
}

class SettingsRepository {
  const new({
    required this.scheduleConfigStore,
    required this.profileSettingsStore,
    required this.attendanceScheduler,
    required this.notificationPermissionRequester,
    required this.batteryOptimizationLauncher,
    this.savedLocationProvider,
    this.profileApiClient,
  });

  final ScheduleConfigStore scheduleConfigStore;
  final ProfileSettingsStore profileSettingsStore;
  final AttendanceScheduler attendanceScheduler;
  final NotificationPermissionRequester notificationPermissionRequester;
  final BatteryOptimizationLauncher batteryOptimizationLauncher;
  final SavedLocationProvider? savedLocationProvider;
  final ProfileApiClient? profileApiClient;

  Future<SettingsSnapshot> loadSettings() async {
    final config = await scheduleConfigStore.loadConfig();
    final profile = await profileSettingsStore.readSettings();
    final savedLoc = await savedLocationProvider?.currentLocation();

    final effectiveOffDays =
        (profile != null &&
            profile.offDaysCustomized &&
            profile.offDays.isNotEmpty)
        ? profile.offDays
        : config.offDays;

    return SettingsSnapshot(
      config: config.copyWith(offDays: effectiveOffDays),
      locationLabel: profile?.companyLocation ?? '',
      latitude: profile?.companyLatitude ?? savedLoc?.latitude,
      longitude: profile?.companyLongitude ?? savedLoc?.longitude,
    );
  }

  Future<void> saveScheduleConfig(ScheduleConfig config) async {
    await scheduleConfigStore.saveConfig(config);
    await attendanceScheduler.syncSchedule(enabled: config.enabled);
    final existing =
        await profileSettingsStore.readSettings() ??
        const SeededProfileSettings();
    await profileSettingsStore.saveSettings(
      existing.copyWith(offDays: config.offDays, offDaysCustomized: true),
    );
  }

  Future<void> saveLocation({
    required String label,
    required double latitude,
    required double longitude,
  }) async {
    final existing =
        await profileSettingsStore.readSettings() ??
        const SeededProfileSettings();
    await profileSettingsStore.saveSettings(
      existing.copyWith(
        companyLocation: label,
        companyLatitude: latitude,
        companyLongitude: longitude,
        locationCustomized: true,
      ),
    );
    await savedLocationProvider?.save(
      LocationSnapshot(
        latitude: latitude,
        longitude: longitude,
        accuracyMeters: 0,
      ),
    );
  }

  Future<SettingsSnapshot> resetToCompanyLocation() async {
    final profile = profileApiClient != null
        ? await profileApiClient!.fetchProfile()
        : defaultFakeProfile;
    final existing =
        await profileSettingsStore.readSettings() ??
        const SeededProfileSettings();
    final updated = existing.copyWith(
      companyLocation: profile.companyAddress,
      companyLatitude: profile.companyLatitude,
      companyLongitude: profile.companyLongitude,
      locationCustomized: false,
    );
    await profileSettingsStore.saveSettings(updated);
    if (profile.companyLatitude != null && profile.companyLongitude != null) {
      await savedLocationProvider?.save(
        LocationSnapshot(
          latitude: profile.companyLatitude!,
          longitude: profile.companyLongitude!,
          accuracyMeters: 0,
        ),
      );
    }
    return await loadSettings();
  }

  Future<bool> requestNotificationPermission() =>
      notificationPermissionRequester.requestPermission();

  Future<bool> openBatteryOptimizationSettings() =>
      batteryOptimizationLauncher.openBatteryOptimizationSettings();
}
