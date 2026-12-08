import 'dart:io';

import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/attendance_repository.dart';
import 'package:auto_attendance/attendance/data/clock.dart';
import 'package:auto_attendance/attendance/data/credential_store.dart';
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
import 'package:auto_attendance/attendance/data/magang_hub_api_client.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:auto_attendance/attendance/data/saved_location_provider.dart';
import 'package:auto_attendance/attendance/data/secure_credential_store.dart';
import 'package:auto_attendance/attendance/data/siap_authenticator.dart';
import 'package:auto_attendance/attendance/service/attendance_service.dart';
import 'package:auto_attendance/auth/data/auth_repository.dart';
import 'package:auto_attendance/auth/data/fake_auth_repository.dart';
import 'package:auto_attendance/auth/data/profile_settings_store.dart';
import 'package:auto_attendance/auth/data/siap_auth_repository.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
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
  );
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
