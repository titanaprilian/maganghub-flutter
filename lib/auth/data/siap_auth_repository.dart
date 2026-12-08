import 'package:auto_attendance/attendance/data/auth_exceptions.dart';
import 'package:auto_attendance/attendance/data/credential_store.dart';
import 'package:auto_attendance/attendance/data/daily_check_state.dart';
import 'package:auto_attendance/attendance/data/location_provider.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:auto_attendance/attendance/data/saved_location_provider.dart';
import 'package:auto_attendance/attendance/data/siap_authenticator.dart';
import 'package:auto_attendance/auth/data/auth_repository.dart';
import 'package:auto_attendance/auth/data/profile_settings_store.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';

bool _defaultAutoAbsentEnabled() => true;

final class SiapAuthRepository implements AuthRepository {
  const new({
    required this._authenticator,
    required this._profileApiClient,
    required this._credentialStore,
    required this._dailyCheckStateStore,
    required this._profileSettingsStore,
    required this._attendanceScheduler,
    this._savedLocationProvider,
    this._isAutoAbsentEnabled = _defaultAutoAbsentEnabled,
  });

  final SiapAuthenticator _authenticator;
  final ProfileApiClient _profileApiClient;
  final CredentialStore _credentialStore;
  final DailyCheckStateStore _dailyCheckStateStore;
  final ProfileSettingsStore _profileSettingsStore;
  final AttendanceScheduler _attendanceScheduler;
  final SavedLocationProvider? _savedLocationProvider;
  final bool Function() _isAutoAbsentEnabled;

  @override
  Future<AuthSessionStatus> checkSession() async {
    final requiresReLogin =
        await _credentialStore.readAuthRequiresReLogin() ||
        await _dailyCheckStateStore.isAuthReLoginRequired();
    if (requiresReLogin) {
      return const AuthSessionReLoginRequired(
        'Your SIAPkerja session expired during a background check.',
      );
    }

    final credentials = await _credentialStore.readCredentials();
    if (credentials == null) {
      return const AuthSessionUnauthenticated();
    }

    try {
      final profile = await _profileApiClient.fetchProfile();
      await _seedProfile(profile);
      return AuthSessionAuthenticated(profile);
    } on AuthCredentialsException catch (e) {
      await _dailyCheckStateStore.setAuthReLoginRequired(true);
      return AuthSessionReLoginRequired(e.message);
    }
  }

  @override
  Future<ParticipantProfile> login({
    required String username,
    required String password,
  }) async {
    final credentials = SiapCredentials(
      username: username.trim(),
      password: password,
    );
    final token = await _authenticator.login(credentials);
    await _credentialStore.saveCredentials(credentials);
    await _credentialStore.writeAccessToken(token);
    await _dailyCheckStateStore.setAuthReLoginRequired(false);

    final profile = await _profileApiClient.fetchProfile();
    await _seedProfile(profile);
    if (_isAutoAbsentEnabled()) {
      await _attendanceScheduler.syncSchedule(enabled: true);
    }
    return profile;
  }

  @override
  Future<void> logout() async {
    await _credentialStore.clear();
    await _dailyCheckStateStore.setAuthReLoginRequired(false);
    await _attendanceScheduler.cancelPeriodicCheck();
  }

  Future<void> _seedProfile(ParticipantProfile profile) async {
    final seeded = await _profileSettingsStore.seedFromProfile(profile);
    final locationProvider = _savedLocationProvider;
    final latitude = seeded.companyLatitude;
    final longitude = seeded.companyLongitude;
    if (locationProvider != null &&
        !seeded.locationCustomized &&
        latitude != null &&
        longitude != null) {
      await locationProvider.save(
        LocationSnapshot(
          latitude: latitude,
          longitude: longitude,
          accuracyMeters: 0,
        ),
      );
    }
  }
}
