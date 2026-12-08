import 'package:auto_attendance/app/theme/app_theme.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:auto_attendance/l10n/l10n.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class App extends StatelessWidget {
  const new({
    required this.attendanceRepository,
    required this.authRepository,
    super.key,
  });

  final AttendanceRepository attendanceRepository;
  final AuthRepository authRepository;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AttendanceRepository>.value(
          value: attendanceRepository,
        ),
        RepositoryProvider<AuthRepository>.value(value: authRepository),
      ],
      child: BlocProvider<AuthBloc>(
        create: (_) =>
            AuthBloc(repository: authRepository)
              ..add(const AuthCheckRequested()),
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AuthGate(),
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        return switch (state) {
          AuthUnknown() => Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(l10n.authCheckingStatus),
                ],
              ),
            ),
          ),
          AuthAuthenticated() => const AttendancePage(),
          AuthUnauthenticated() ||
          AuthSubmitting() ||
          AuthReLoginRequired() ||
          AuthFailure() => const LoginPage(),
        };
      },
    );
  }
}
