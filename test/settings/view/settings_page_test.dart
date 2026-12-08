import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:auto_attendance/settings/settings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/helpers.dart';

class _MockAttendanceScheduler extends Mock implements AttendanceScheduler;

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
  });
}
