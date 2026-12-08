part of 'auth_bloc.dart';

@immutable
sealed class AuthEvent {
  const new();
}

final class AuthCheckRequested extends AuthEvent {
  const new();
}

final class AuthLoginSubmitted extends AuthEvent {
  const new({required this.username, required this.password});

  final String username;
  final String password;
}

final class AuthLogoutRequested extends AuthEvent {
  const new();
}
