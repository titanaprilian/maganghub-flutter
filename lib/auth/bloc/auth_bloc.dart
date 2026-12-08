import 'dart:io';

import 'package:auto_attendance/attendance/data/auth_exceptions.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:auto_attendance/auth/data/auth_repository.dart';
import 'package:bloc/bloc.dart';
import 'package:meta/meta.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  new({required this._repository}) : super(const AuthUnknown()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<AuthLoginSubmitted>(_onLoginSubmitted);
    on<AuthLogoutRequested>(_onLogoutRequested);
  }

  final AuthRepository _repository;

  Future<void> _onCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    try {
      final status = await _repository.checkSession();
      emit(switch (status) {
        AuthSessionUnauthenticated() => const AuthUnauthenticated(),
        AuthSessionReLoginRequired(:final reason) => AuthReLoginRequired(
          reason,
        ),
        AuthSessionAuthenticated(:final profile) => AuthAuthenticated(profile),
      });
    } on Object catch (error) {
      emit(AuthFailure(_safeErrorMessage(error)));
    }
  }

  Future<void> _onLoginSubmitted(
    AuthLoginSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthSubmitting());
    try {
      final profile = await _repository.login(
        username: event.username,
        password: event.password,
      );
      emit(AuthAuthenticated(profile));
    } on Object catch (error) {
      emit(AuthFailure(_safeErrorMessage(error)));
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _repository.logout();
    emit(const AuthUnauthenticated());
  }

  String _safeErrorMessage(Object error) => switch (error) {
    AuthCredentialsException() =>
      'Invalid SIAPkerja email/username or password.',
    SocketException() =>
      'Unable to reach SIAPkerja. Check your internet connection and '
          'try again.',
    _ => 'SIAPkerja sign-in could not be completed. Please try again.',
  };
}
