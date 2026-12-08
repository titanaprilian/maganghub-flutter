import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository;

void main() {
  group('AuthBloc', () {
    late _MockAuthRepository repository;

    const sampleProfile = ParticipantProfile(
      companyLatitude: -6.2,
      companyLongitude: 106.8,
      companyAddress: 'Kemnaker RI',
      offDays: ['Saturday', 'Sunday'],
    );

    setUp(() {
      repository = _MockAuthRepository();
    });

    test('initial state is AuthUnknown', () {
      final bloc = AuthBloc(repository: repository);
      expect(bloc.state, const AuthUnknown());
      expect(const AuthUnknown().hashCode, const AuthUnknown().hashCode);
      expect(
        const AuthUnauthenticated().hashCode,
        const AuthUnauthenticated().hashCode,
      );
      expect(const AuthSubmitting().hashCode, const AuthSubmitting().hashCode);
      expect(
        const AuthAuthenticated(sampleProfile).hashCode,
        const AuthAuthenticated(sampleProfile).hashCode,
      );
      expect(
        const AuthReLoginRequired('x').hashCode,
        const AuthReLoginRequired('x').hashCode,
      );
      expect(const AuthFailure('x').hashCode, const AuthFailure('x').hashCode);
    });

    group('AuthCheckRequested', () {
      blocTest<AuthBloc, AuthState>(
        'emits AuthUnauthenticated when session is unauthenticated',
        setUp: () {
          when(() => repository.checkSession())
              .thenAnswer((_) async => const AuthSessionUnauthenticated());
        },
        build: () => AuthBloc(repository: repository),
        act: (bloc) => bloc.add(const AuthCheckRequested()),
        expect: () => const <AuthState>[AuthUnauthenticated()],
      );

      blocTest<AuthBloc, AuthState>(
        'emits AuthAuthenticated when session is authenticated',
        setUp: () {
          when(() => repository.checkSession()).thenAnswer(
            (_) async => const AuthSessionAuthenticated(sampleProfile),
          );
        },
        build: () => AuthBloc(repository: repository),
        act: (bloc) => bloc.add(const AuthCheckRequested()),
        expect: () => const <AuthState>[AuthAuthenticated(sampleProfile)],
      );

      blocTest<AuthBloc, AuthState>(
        'emits AuthReLoginRequired when re-login is required',
        setUp: () {
          when(() => repository.checkSession()).thenAnswer(
            (_) async => const AuthSessionReLoginRequired('Session expired.'),
          );
        },
        build: () => AuthBloc(repository: repository),
        act: (bloc) => bloc.add(const AuthCheckRequested()),
        expect: () => const <AuthState>[
          AuthReLoginRequired('Session expired.'),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'emits AuthFailure when checkSession throws',
        setUp: () {
          when(() => repository.checkSession())
              .thenThrow(const SocketException('No internet'));
        },
        build: () => AuthBloc(repository: repository),
        act: (bloc) => bloc.add(const AuthCheckRequested()),
        expect: () => const <AuthState>[
          AuthFailure(
            'Unable to reach SIAPkerja. Check your internet connection and '
            'try again.',
          ),
        ],
      );
    });

    group('AuthLoginSubmitted', () {
      blocTest<AuthBloc, AuthState>(
        'emits AuthSubmitting then AuthAuthenticated on login success',
        setUp: () {
          when(
            () => repository.login(
              username: 'intern@example.com',
              password: 'secret',
            ),
          ).thenAnswer((_) async => sampleProfile);
        },
        build: () => AuthBloc(repository: repository),
        act: (bloc) => bloc.add(
          const AuthLoginSubmitted(
            username: 'intern@example.com',
            password: 'secret',
          ),
        ),
        expect: () => const <AuthState>[
          AuthSubmitting(),
          AuthAuthenticated(sampleProfile),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'emits AuthSubmitting then AuthFailure on invalid credentials',
        setUp: () {
          when(
            () => repository.login(
              username: 'intern@example.com',
              password: 'wrong',
            ),
          ).thenThrow(const AuthCredentialsException());
        },
        build: () => AuthBloc(repository: repository),
        act: (bloc) => bloc.add(
          const AuthLoginSubmitted(
            username: 'intern@example.com',
            password: 'wrong',
          ),
        ),
        expect: () => const <AuthState>[
          AuthSubmitting(),
          AuthFailure('Invalid SIAPkerja email/username or password.'),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'emits AuthSubmitting then AuthFailure on offline SocketException',
        setUp: () {
          when(
            () => repository.login(
              username: 'intern@example.com',
              password: 'secret',
            ),
          ).thenThrow(const SocketException('Connection failed'));
        },
        build: () => AuthBloc(repository: repository),
        act: (bloc) => bloc.add(
          const AuthLoginSubmitted(
            username: 'intern@example.com',
            password: 'secret',
          ),
        ),
        expect: () => const <AuthState>[
          AuthSubmitting(),
          AuthFailure(
            'Unable to reach SIAPkerja. Check your internet connection and '
            'try again.',
          ),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'emits AuthSubmitting then AuthFailure on SsoFlowException',
        setUp: () {
          when(
            () => repository.login(
              username: 'intern@example.com',
              password: 'secret',
            ),
          ).thenThrow(
            const SsoFlowException(step: 2, message: 'Missing CSRF token.'),
          );
        },
        build: () => AuthBloc(repository: repository),
        act: (bloc) => bloc.add(
          const AuthLoginSubmitted(
            username: 'intern@example.com',
            password: 'secret',
          ),
        ),
        expect: () => const <AuthState>[
          AuthSubmitting(),
          AuthFailure(
            'SIAPkerja sign-in could not be completed. Please try again.',
          ),
        ],
      );
    });

    group('AuthLogoutRequested', () {
      blocTest<AuthBloc, AuthState>(
        'calls logout and emits AuthUnauthenticated',
        setUp: () {
          when(() => repository.logout()).thenAnswer((_) async {});
        },
        build: () => AuthBloc(repository: repository),
        seed: () => const AuthAuthenticated(sampleProfile),
        act: (bloc) => bloc.add(const AuthLogoutRequested()),
        expect: () => const <AuthState>[AuthUnauthenticated()],
        verify: (_) {
          verify(() => repository.logout()).called(1);
        },
      );
    });
  });
}
