import 'dart:io';

import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/attendance_repository.dart';
import 'package:auto_attendance/attendance/data/clock.dart';
import 'package:auto_attendance/attendance/data/credential_store.dart';
import 'package:auto_attendance/attendance/data/daily_check_state.dart';
import 'package:auto_attendance/attendance/data/dry_run_attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/fake_attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/fake_attendance_notifier.dart';
import 'package:auto_attendance/attendance/data/fake_clock.dart';
import 'package:auto_attendance/attendance/data/fake_daily_check_state_store.dart';
import 'package:auto_attendance/attendance/data/fake_holiday_provider.dart';
import 'package:auto_attendance/attendance/data/fake_location_provider.dart';
import 'package:auto_attendance/attendance/data/fake_logbook_pool_repository.dart';
import 'package:auto_attendance/attendance/data/file_daily_check_state_store.dart';
import 'package:auto_attendance/attendance/data/file_logbook_pool_repository.dart';
import 'package:auto_attendance/attendance/data/holiday_provider.dart';
import 'package:auto_attendance/attendance/data/local_attendance_notifier.dart';
import 'package:auto_attendance/attendance/data/logbook_pool_repository.dart';
import 'package:auto_attendance/attendance/data/magang_hub_api_client.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:auto_attendance/attendance/data/platform_bridges.dart';
import 'package:auto_attendance/attendance/data/saved_location_provider.dart';
import 'package:auto_attendance/attendance/data/schedule_config.dart';
import 'package:auto_attendance/attendance/data/schedule_config_store.dart';
import 'package:auto_attendance/attendance/data/secure_credential_store.dart';
import 'package:auto_attendance/attendance/data/siap_authenticator.dart';
import 'package:auto_attendance/attendance/service/attendance_service.dart';
import 'package:auto_attendance/auth/data/auth_repository.dart';
import 'package:auto_attendance/auth/data/fake_auth_repository.dart';
import 'package:auto_attendance/auth/data/profile_settings_store.dart';
import 'package:auto_attendance/auth/data/siap_auth_repository.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:auto_attendance/settings/data/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum AppFlavor {
  development,
  staging,
  production;

  static AppFlavor fromName(String? name) => switch (name) {
    'staging' => AppFlavor.staging,
    'production' => AppFlavor.production,
    _ => AppFlavor.development,
  };
}

@visibleForTesting
AttendanceLogContent fallbackLogContent(DateTime date) =>
    const AttendanceLogContent(
      activityLog: '',
      lessonLearned: '',
      obstacles: '',
    );

MagangHubApiClient _buildMagangHubClient({
  http.Client? httpClient,
  CredentialStore? credentialStore,
}) {
  final client = httpClient ?? http.Client();
  return MagangHubApiClient(
    client: client,
    authenticator: SiapSsoAuthenticator(client: client),
    credentialStore: credentialStore ?? const SecureCredentialStore(),
    logContent: fallbackLogContent,
  );
}

AttendanceApiClient _apiClientForFlavor(
  AppFlavor flavor,
  MagangHubApiClient realClient,
) => flavor == AppFlavor.staging
    ? DryRunAttendanceApiClient(realClient)
    : realClient;

AttendanceRepository buildAttendanceRepositoryForFlavor(
  AppFlavor flavor, {
  http.Client? httpClient,
  CredentialStore? credentialStore,
}) {
  if (flavor == AppFlavor.development) {
    return AttendanceRepository(
      apiClient: FakeAttendanceApiClient(),
      clock: FakeClock(),
    );
  }
  final realClient = _buildMagangHubClient(
    httpClient: httpClient,
    credentialStore: credentialStore,
  );
  return AttendanceRepository(
    apiClient: _apiClientForFlavor(flavor, realClient),
    clock: const SystemClock(),
  );
}

AttendanceService buildAttendanceServiceForFlavor(
  AppFlavor flavor, {
  required Directory? supportDirectory,
  http.Client? httpClient,
  CredentialStore? credentialStore,
  ScheduleConfig config = const ScheduleConfig(),
}) {
  if (flavor == AppFlavor.development) {
    return AttendanceService(
      clock: FakeClock(),
      apiClient: FakeAttendanceApiClient(),
      locationProvider: FakeLocationProvider(),
      notifier: FakeAttendanceNotifier(),
      holidayProvider: FakeHolidayProvider(),
      logbookPool: FakeLogbookPoolRepository(),
      stateStore: FakeDailyCheckStateStore(),
      config: config,
    );
  }
  final dir = supportDirectory!;
  const clock = SystemClock();
  final realClient = _buildMagangHubClient(
    httpClient: httpClient,
    credentialStore: credentialStore,
  );
  return AttendanceService(
    clock: clock,
    apiClient: _apiClientForFlavor(flavor, realClient),
    locationProvider: SavedLocationProvider(
      storageFile: File('${dir.path}/saved_location.json'),
      profileApiClient: realClient,
    ),
    notifier: LocalAttendanceNotifier(),
    holidayProvider: ApiHolidayProvider(realClient),
    logbookPool: FileLogbookPoolRepository(
      storageFile: File('${dir.path}/logs_pool.json'),
      clock: clock,
    ),
    stateStore: FileDailyCheckStateStore(
      storageFile: File('${dir.path}/daily_check_state.json'),
    ),
    config: config,
  );
}

LogbookPoolRepository buildLogbookPoolRepositoryForFlavor(
  AppFlavor flavor, {
  required Directory? supportDirectory,
}) {
  if (flavor == AppFlavor.development) {
    return FakeLogbookPoolRepository();
  }
  final dir = supportDirectory!;
  return FileLogbookPoolRepository(
    storageFile: File('${dir.path}/logs_pool.json'),
    clock: const SystemClock(),
  );
}

DailyCheckStateStore buildDailyCheckStateStoreForFlavor(
  AppFlavor flavor, {
  required Directory? supportDirectory,
}) {
  if (flavor == AppFlavor.development) {
    return FakeDailyCheckStateStore();
  }
  final dir = supportDirectory!;
  return FileDailyCheckStateStore(
    storageFile: File('${dir.path}/daily_check_state.json'),
  );
}

ScheduleConfigStore buildScheduleConfigStoreForFlavor(
  AppFlavor flavor, {
  required Directory? supportDirectory,
}) {
  if (flavor == AppFlavor.development) {
    return FakeScheduleConfigStore();
  }
  final dir = supportDirectory!;
  return FileScheduleConfigStore(
    storageFile: File('${dir.path}/schedule_config.json'),
  );
}

SettingsRepository buildSettingsRepositoryForFlavor(
  AppFlavor flavor, {
  required Directory? supportDirectory,
  http.Client? httpClient,
  CredentialStore? credentialStore,
  AttendanceScheduler? attendanceScheduler,
}) {
  if (flavor == AppFlavor.development) {
    return SettingsRepository(
      scheduleConfigStore: FakeScheduleConfigStore(),
      profileSettingsStore: FakeProfileSettingsStore(
        initialSettings: SeededProfileSettings(
          companyLatitude: defaultFakeProfile.companyLatitude,
          companyLongitude: defaultFakeProfile.companyLongitude,
          companyLocation: defaultFakeProfile.companyAddress,
          offDays: ScheduleConfig.parseOffDays(defaultFakeProfile.offDays),
        ),
      ),
      attendanceScheduler: _FakeUiAttendanceScheduler(),
      notificationPermissionRequester: FakeNotificationPermissionRequester(),
      batteryOptimizationLauncher: FakeBatteryOptimizationLauncher(),
    );
  }
  final dir = supportDirectory!;
  final realClient = _buildMagangHubClient(
    httpClient: httpClient,
    credentialStore: credentialStore,
  );
  return SettingsRepository(
    scheduleConfigStore: FileScheduleConfigStore(
      storageFile: File('${dir.path}/schedule_config.json'),
    ),
    profileSettingsStore: FileProfileSettingsStore(
      storageFile: File('${dir.path}/profile_settings.json'),
    ),
    attendanceScheduler:
        attendanceScheduler ?? WorkmanagerAttendanceScheduler(),
    notificationPermissionRequester: LocalNotificationPermissionRequester(),
    batteryOptimizationLauncher:
        const MethodChannelBatteryOptimizationLauncher(),
    savedLocationProvider: SavedLocationProvider(
      storageFile: File('${dir.path}/saved_location.json'),
      profileApiClient: realClient,
    ),
    profileApiClient: realClient,
  );
}

final class _FakeUiAttendanceScheduler implements AttendanceScheduler {
  @override
  Future<void> cancelPeriodicCheck() async {}

  @override
  Future<void> registerPeriodicCheck() async {}

  @override
  Future<void> syncSchedule({required bool enabled}) async {}
}

AuthRepository buildAuthRepositoryForFlavor(
  AppFlavor flavor, {
  required Directory? supportDirectory,
  http.Client? httpClient,
  CredentialStore? credentialStore,
  AttendanceScheduler? attendanceScheduler,
}) {
  if (flavor == AppFlavor.development) {
    return FakeAuthRepository();
  }
  final dir = supportDirectory!;
  final client = httpClient ?? http.Client();
  final store = credentialStore ?? const SecureCredentialStore();
  final authenticator = SiapSsoAuthenticator(client: client);
  final apiClient = MagangHubApiClient(
    client: client,
    authenticator: authenticator,
    credentialStore: store,
    logContent: fallbackLogContent,
  );
  return SiapAuthRepository(
    authenticator: authenticator,
    profileApiClient: apiClient,
    credentialStore: store,
    dailyCheckStateStore: FileDailyCheckStateStore(
      storageFile: File('${dir.path}/daily_check_state.json'),
    ),
    profileSettingsStore: FileProfileSettingsStore(
      storageFile: File('${dir.path}/profile_settings.json'),
    ),
    attendanceScheduler:
        attendanceScheduler ?? WorkmanagerAttendanceScheduler(),
    savedLocationProvider: SavedLocationProvider(
      storageFile: File('${dir.path}/saved_location.json'),
      profileApiClient: apiClient,
    ),
  );
}
