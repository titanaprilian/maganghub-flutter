import 'package:auto_attendance/attendance/data/auth_exceptions.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:auto_attendance/auth/data/auth_repository.dart';

const defaultFakeProfile = ParticipantProfile(
  companyLatitude: -6.2356,
  companyLongitude: 106.8295,
  companyAddress: 'Kementerian Ketenagakerjaan RI, Jakarta Selatan',
  offDays: ['Saturday', 'Sunday'],
);

final class FakeAuthRepository implements AuthRepository {
  new({
    this.isAuthenticated = false,
    this.requiresReLogin = false,
    this.reLoginReason =
        'Your SIAPkerja session expired during a background check.',
    this.profile = defaultFakeProfile,
    this.loginError,
    this.checkSessionError,
  });

  bool isAuthenticated;
  bool requiresReLogin;
  String reLoginReason;
  ParticipantProfile profile;
  Exception? loginError;
  Exception? checkSessionError;
  String? lastUsername;
  int scheduleCount = 0;
  int cancelCount = 0;

  @override
  Future<AuthSessionStatus> checkSession() async {
    final error = checkSessionError;
    if (error != null) throw error;
    if (requiresReLogin) return AuthSessionReLoginRequired(reLoginReason);
    if (!isAuthenticated) return const AuthSessionUnauthenticated();
    return AuthSessionAuthenticated(profile);
  }

  @override
  Future<ParticipantProfile> login({
    required String username,
    required String password,
  }) async {
    final error = loginError;
    if (error != null) throw error;
    if (username.trim().isEmpty || password.isEmpty) {
      throw const AuthCredentialsException();
    }
    lastUsername = username.trim();
    isAuthenticated = true;
    requiresReLogin = false;
    scheduleCount += 1;
    return profile;
  }

  @override
  Future<void> logout() async {
    isAuthenticated = false;
    requiresReLogin = false;
    cancelCount += 1;
  }
}
