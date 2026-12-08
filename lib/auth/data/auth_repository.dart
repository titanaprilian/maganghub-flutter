import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:flutter/foundation.dart';

@immutable
sealed class AuthSessionStatus {
  const new();
}

final class AuthSessionUnauthenticated extends AuthSessionStatus {
  const new();

  @override
  bool operator ==(Object other) => other is AuthSessionUnauthenticated;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class AuthSessionReLoginRequired extends AuthSessionStatus {
  const new(this.reason);

  final String reason;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthSessionReLoginRequired && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;
}

final class AuthSessionAuthenticated extends AuthSessionStatus {
  const new(this.profile);

  final ParticipantProfile profile;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthSessionAuthenticated && other.profile == profile;

  @override
  int get hashCode => profile.hashCode;
}

abstract interface class AuthRepository {
  Future<AuthSessionStatus> checkSession();

  Future<ParticipantProfile> login({
    required String username,
    required String password,
  });

  Future<void> logout();
}
