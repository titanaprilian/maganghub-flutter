import 'package:auto_attendance/auth/auth.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/helpers.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc;

void main() {
  setUpAll(() {
    registerFallbackValue(const AuthCheckRequested());
  });

  group('LoginView', () {
    late _MockAuthBloc authBloc;

    setUp(() {
      authBloc = _MockAuthBloc();
    });

    testWidgets('validates empty username and password before submitting', (
      tester,
    ) async {
      when(() => authBloc.state).thenReturn(const AuthUnauthenticated());

      await tester.pumpApp(
        BlocProvider<AuthBloc>.value(value: authBloc, child: const LoginView()),
      );

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pump();

      expect(
        find.text('Enter your SIAPkerja email or username.'),
        findsOneWidget,
      );
      expect(find.text('Enter your SIAPkerja password.'), findsOneWidget);
      verifyNever(() => authBloc.add(any(that: isA<AuthLoginSubmitted>())));
    });

    testWidgets('dispatches AuthLoginSubmitted with entered credentials', (
      tester,
    ) async {
      when(() => authBloc.state).thenReturn(const AuthUnauthenticated());

      await tester.pumpApp(
        BlocProvider<AuthBloc>.value(value: authBloc, child: const LoginView()),
      );

      await tester.enterText(
        find.byKey(const Key('login_username_field')),
        'intern@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'secret123',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      verify(
        () => authBloc.add(
          any(
            that: isA<AuthLoginSubmitted>()
                .having((e) => e.username, 'username', 'intern@example.com')
                .having((e) => e.password, 'password', 'secret123'),
          ),
        ),
      ).called(1);
    });

    testWidgets('toggles password visibility', (tester) async {
      when(() => authBloc.state).thenReturn(const AuthUnauthenticated());

      await tester.pumpApp(
        BlocProvider<AuthBloc>.value(value: authBloc, child: const LoginView()),
      );

      final toggle = find.byKey(const Key('login_password_visibility_toggle'));
      expect(toggle, findsOneWidget);
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

      await tester.tap(toggle);
      await tester.pump();

      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    });

    testWidgets(
      'shows loading state and disables submit while AuthSubmitting',
      (tester) async {
        when(() => authBloc.state).thenReturn(const AuthSubmitting());

        await tester.pumpApp(
          BlocProvider<AuthBloc>.value(
            value: authBloc,
            child: const LoginView(),
          ),
        );

        expect(find.text('Signing in...'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        final button = tester.widget<FilledButton>(
          find.byKey(const Key('login_submit_button')),
        );
        expect(button.onPressed, isNull);
      },
    );

    testWidgets('displays error banner on AuthFailure', (tester) async {
      when(() => authBloc.state).thenReturn(
        const AuthFailure('Invalid SIAPkerja email/username or password.'),
      );

      await tester.pumpApp(
        BlocProvider<AuthBloc>.value(value: authBloc, child: const LoginView()),
      );

      expect(find.byKey(const Key('login_error_banner')), findsOneWidget);
      expect(
        find.text('Invalid SIAPkerja email/username or password.'),
        findsOneWidget,
      );
    });

    testWidgets('displays re-login banner on AuthReLoginRequired', (
      tester,
    ) async {
      when(() => authBloc.state).thenReturn(
        const AuthReLoginRequired(
          'Your SIAPkerja session expired during a background check.',
        ),
      );

      await tester.pumpApp(
        BlocProvider<AuthBloc>.value(value: authBloc, child: const LoginView()),
      );

      expect(find.byKey(const Key('login_relogin_banner')), findsOneWidget);
      expect(find.text('Session expired'), findsOneWidget);
      expect(
        find.text('Your SIAPkerja session expired during a background check.'),
        findsOneWidget,
      );
    });

    testWidgets('uses fallback copy when AuthReLoginRequired reason is empty', (
      tester,
    ) async {
      when(() => authBloc.state).thenReturn(const AuthReLoginRequired(''));

      await tester.pumpApp(
        BlocProvider<AuthBloc>.value(value: authBloc, child: const LoginView()),
      );

      expect(
        find.text(
          'Your SIAPkerja session expired. Sign in again to resume '
          'auto-attendance.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders privacy note and scales cleanly at 2.0x text scale', (
      tester,
    ) async {
      when(() => authBloc.state).thenReturn(const AuthUnauthenticated());

      await tester.pumpApp(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: BlocProvider<AuthBloc>.value(
            value: authBloc,
            child: const LoginView(),
          ),
        ),
      );

      expect(find.textContaining('Android Keystore'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
