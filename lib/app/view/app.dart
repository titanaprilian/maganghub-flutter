import 'package:auto_attendance/app/theme/app_theme.dart';
import 'package:auto_attendance/app/view/home_shell.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:auto_attendance/l10n/l10n.dart';
import 'package:auto_attendance/settings/settings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class App extends StatelessWidget {
  new({
    required this.attendanceRepository,
    required this.authRepository,
    LogbookPoolRepository? logbookPoolRepository,
    ScheduleConfigStore? scheduleConfigStore,
    DailyCheckStateStore? dailyCheckStateStore,
    SettingsRepository? settingsRepository,
    JsonFilePicker? jsonFilePicker,
    Clock? clock,
    super.key,
  }) : logbookPoolRepository =
           logbookPoolRepository ?? FakeLogbookPoolRepository(),
       scheduleConfigStore = scheduleConfigStore ?? FakeScheduleConfigStore(),
       dailyCheckStateStore =
           dailyCheckStateStore ?? FakeDailyCheckStateStore(),
       settingsRepository =
           settingsRepository ??
           SettingsRepository(
             scheduleConfigStore:
                 scheduleConfigStore ?? FakeScheduleConfigStore(),
             profileSettingsStore: FakeProfileSettingsStore(
               initialSettings: SeededProfileSettings(
                 companyLatitude: defaultFakeProfile.companyLatitude,
                 companyLongitude: defaultFakeProfile.companyLongitude,
                 companyLocation: defaultFakeProfile.companyAddress,
                 offDays: ScheduleConfig.parseOffDays(
                   defaultFakeProfile.offDays,
                 ),
               ),
             ),
             attendanceScheduler: _NoopScheduler(),
             notificationPermissionRequester:
                 FakeNotificationPermissionRequester(),
             batteryOptimizationLauncher: FakeBatteryOptimizationLauncher(),
           ),
       jsonFilePicker = jsonFilePicker ?? FakeJsonFilePicker(),
       clock = clock ?? FakeClock();

  final AttendanceRepository attendanceRepository;
  final AuthRepository authRepository;
  final LogbookPoolRepository logbookPoolRepository;
  final ScheduleConfigStore scheduleConfigStore;
  final DailyCheckStateStore dailyCheckStateStore;
  final SettingsRepository settingsRepository;
  final JsonFilePicker jsonFilePicker;
  final Clock clock;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AttendanceRepository>.value(
          value: attendanceRepository,
        ),
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<LogbookPoolRepository>.value(
          value: logbookPoolRepository,
        ),
        RepositoryProvider<ScheduleConfigStore>.value(
          value: scheduleConfigStore,
        ),
        RepositoryProvider<DailyCheckStateStore>.value(
          value: dailyCheckStateStore,
        ),
        RepositoryProvider<SettingsRepository>.value(value: settingsRepository),
        RepositoryProvider<JsonFilePicker>.value(value: jsonFilePicker),
        RepositoryProvider<Clock>.value(value: clock),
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

final class _NoopScheduler implements AttendanceScheduler {
  @override
  Future<void> cancelPeriodicCheck() async {}

  @override
  Future<void> registerPeriodicCheck() async {}

  @override
  Future<void> syncSchedule({required bool enabled}) async {}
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
          AuthAuthenticated() => const HomeShell(),
          AuthUnauthenticated() ||
          AuthSubmitting() ||
          AuthReLoginRequired() ||
          AuthFailure() => const LoginPage(),
        };
      },
    );
  }
}
