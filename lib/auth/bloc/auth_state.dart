part of 'auth_bloc.dart';

@immutable
sealed class AuthState {
  const new();
}

final class AuthUnknown extends AuthState {
  const new();

  @override
  bool operator ==(Object other) => other is AuthUnknown;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class AuthUnauthenticated extends AuthState {
  const new();

  @override
  bool operator ==(Object other) => other is AuthUnauthenticated;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class AuthSubmitting extends AuthState {
  const new();

  @override
  bool operator ==(Object other) => other is AuthSubmitting;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class AuthAuthenticated extends AuthState {
  const new(this.profile);

  final ParticipantProfile profile;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthAuthenticated && other.profile == profile;

  @override
  int get hashCode => profile.hashCode;
}

final class AuthReLoginRequired extends AuthState {
  const new(this.reason);

  final String reason;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthReLoginRequired && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;
}

final class AuthFailure extends AuthState {
  const new(this.message);

  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthFailure && other.message == message;

  @override
  int get hashCode => message.hashCode;
}
