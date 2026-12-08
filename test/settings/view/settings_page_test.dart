import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:auto_attendance/settings/settings.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/helpers.dart';

class _MockAttendanceScheduler extends Mock implements AttendanceScheduler;

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc;

void main() {
  group('SettingsPage', () {
    late FakeScheduleConfigStore scheduleStore;
    late FakeProfileSettingsStore profileStore;
    late _MockAttendanceScheduler scheduler;
    late FakeNotificationPermissionRequester permissionRequester;
    late FakeBatteryOptimizationLauncher batteryLauncher;
    late SettingsRepository repository;

    setUp(() {
      scheduleStore = FakeScheduleConfigStore();
      profileStore = FakeProfileSettingsStore(
        initialSettings: SeededProfileSettings(
          companyLatitude: defaultFakeProfile.companyLatitude,
          companyLongitude: defaultFakeProfile.companyLongitude,
          companyLocation: defaultFakeProfile.companyAddress,
          offDays: const {DateTime.saturday, DateTime.sunday},
        ),
      );
      scheduler = _MockAttendanceScheduler();
      when(() => scheduler.syncSchedule(enabled: any(named: 'enabled')))
          .thenAnswer((_) async {});
      permissionRequester = FakeNotificationPermissionRequester();
      batteryLauncher = FakeBatteryOptimizationLauncher();
      repository = SettingsRepository(
        scheduleConfigStore: scheduleStore,
        profileSettingsStore: profileStore,
        attendanceScheduler: scheduler,
        notificationPermissionRequester: permissionRequester,
        batteryOptimizationLauncher: batteryLauncher,
      );
    });

    testWidgets('renders schedule, location, battery helper, and toggles', (
      tester,
    ) async {
      await tester.pumpApp(
        BlocProvider<SettingsBloc>(
          create: (_) =>
              SettingsBloc(repository: repository)
                ..add(const SettingsLoadRequested()),
          child: const SettingsView(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('16:00 WIB'), findsOneWidget);
      expect(find.text('23:30 WIB'), findsOneWidget);
      expect(find.text('Keep background checks reliable'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings_battery_open_button')));
      await tester.pumpAndSettle();
      expect(batteryLauncher.openCount, 1);

      await tester.tap(
        find.byKey(const Key('settings_battery_dismiss_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Keep background checks reliable'), findsNothing);
    });

    testWidgets('edits location and resets to company location', (
      tester,
    ) async {
      await tester.pumpApp(
        BlocProvider<SettingsBloc>(
          create: (_) =>
              SettingsBloc(repository: repository)
                ..add(const SettingsLoadRequested()),
          child: const SettingsView(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('settings_location_label_field')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('settings_location_label_field')),
        'Custom Office',
      );
      await tester.enterText(
        find.byKey(const Key('settings_latitude_field')),
        '-7.25',
      );
      await tester.enterText(
        find.byKey(const Key('settings_longitude_field')),
        '112.75',
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings_save_location_button')),
      );
      await tester.tap(find.byKey(const Key('settings_save_location_button')));
      await tester.pumpAndSettle();

      final saved = await profileStore.readSettings();
      expect(saved?.companyLocation, 'Custom Office');
      expect(saved?.companyLatitude, -7.25);

      await tester.ensureVisible(
        find.byKey(const Key('settings_reset_location_button')),
      );
      await tester.tap(find.byKey(const Key('settings_reset_location_button')));
      await tester.pumpAndSettle();

      final reset = await profileStore.readSettings();
      expect(reset?.companyLocation, defaultFakeProfile.companyAddress);
      expect(reset?.locationCustomized, isFalse);
    });

    testWidgets(
      'SettingsPage toggles switches, picks times, shows validation error, '
      'validates location, and logs out',
      (tester) async {
        final authBloc = _MockAuthBloc();
        when(() => authBloc.state)
            .thenReturn(const AuthAuthenticated(defaultFakeProfile));

        await tester.pumpApp(
          MultiRepositoryProvider(
            providers: [
              RepositoryProvider<SettingsRepository>.value(value: repository),
            ],
            child: BlocProvider<AuthBloc>.value(
              value: authBloc,
              child: const SettingsPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('settings_master_toggle')));
        await tester.pumpAndSettle();
        expect((await scheduleStore.loadConfig()).enabled, isFalse);

        await tester.ensureVisible(find.byKey(const Key('settings_offday_1')));
        await tester.tap(find.byKey(const Key('settings_offday_1')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('settings_holidays_toggle')),
        );
        await tester.tap(find.byKey(const Key('settings_holidays_toggle')));
        await tester.pumpAndSettle();
        expect(
          (await scheduleStore.loadConfig()).checkNationalHolidays,
          isFalse,
        );

        // Pick an invalid reminder time (>= 23:30) to show validation error.
        await tester.ensureVisible(
          find.byKey(const Key('settings_reminder_time_tile')),
        );
        await tester.tap(find.byKey(const Key('settings_reminder_time_tile')));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.keyboard_outlined));
        await tester.pumpAndSettle();
        final fields = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(fields.at(0), '23');
        await tester.enterText(fields.at(1), '45');
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('settings_time_validation_error')),
          findsOneWidget,
        );

        // Pick a valid deadline time.
        await tester.ensureVisible(
          find.byKey(const Key('settings_deadline_time_tile')),
        );
        await tester.tap(find.byKey(const Key('settings_deadline_time_tile')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        // Trigger location form validation errors.
        await tester.ensureVisible(
          find.byKey(const Key('settings_location_label_field')),
        );
        await tester.enterText(
          find.byKey(const Key('settings_location_label_field')),
          '',
        );
        await tester.enterText(
          find.byKey(const Key('settings_latitude_field')),
          'abc',
        );
        await tester.enterText(
          find.byKey(const Key('settings_longitude_field')),
          'xyz',
        );
        await tester.ensureVisible(
          find.byKey(const Key('settings_save_location_button')),
        );
        await tester.tap(
          find.byKey(const Key('settings_save_location_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('This field is required.'), findsOneWidget);
        expect(
          find.text('Enter valid numeric latitude and longitude.'),
          findsNWidgets(2),
        );

        // Logout.
        await tester.ensureVisible(
          find.byKey(const Key('settings_logout_button')),
        );
        await tester.tap(find.byKey(const Key('settings_logout_button')));
        verify(() => authBloc.add(const AuthLogoutRequested())).called(1);
      },
    );
  });
}
