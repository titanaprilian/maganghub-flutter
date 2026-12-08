import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:auto_attendance/settings/settings.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAttendanceScheduler extends Mock implements AttendanceScheduler;

class _MockSettingsRepository extends Mock implements SettingsRepository;

void main() {
  group('SettingsBloc', () {
    late FakeScheduleConfigStore scheduleStore;
    late FakeProfileSettingsStore profileStore;
    late _MockAttendanceScheduler scheduler;
    late FakeNotificationPermissionRequester permissionRequester;
    late FakeBatteryOptimizationLauncher batteryLauncher;
    late SettingsRepository repository;
    late SettingsRepository mockRepo;

    setUp(() {
      scheduleStore = FakeScheduleConfigStore();
      profileStore = FakeProfileSettingsStore(
        initialSettings: const SeededProfileSettings(
          companyLatitude: -6.2356,
          companyLongitude: 106.8295,
          companyLocation: 'Kemnaker',
          offDays: {DateTime.saturday, DateTime.sunday},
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

    test('initial state is SettingsState with initial status', () {
      final bloc = SettingsBloc(repository: repository);
      expect(bloc.state, const SettingsState());
      expect(bloc.state.hashCode, const SettingsState().hashCode);
    });

    blocTest<SettingsBloc, SettingsState>(
      'loads config and location on SettingsLoadRequested',
      build: () => SettingsBloc(repository: repository),
      act: (bloc) => bloc.add(const SettingsLoadRequested()),
      expect: () => [
        const SettingsState(status: SettingsStatus.loading),
        isA<SettingsState>()
            .having((s) => s.status, 'status', SettingsStatus.loaded)
            .having((s) => s.locationLabel, 'locationLabel', 'Kemnaker')
            .having((s) => s.latitude, 'latitude', -6.2356)
            .having((s) => s.longitude, 'longitude', 106.8295),
      ],
    );

    blocTest<SettingsBloc, SettingsState>(
      'toggles master switch and requests notification permission '
      'when enabling',
      setUp: () async {
        await scheduleStore.saveConfig(const ScheduleConfig(enabled: false));
      },
      build: () => SettingsBloc(repository: repository),
      act: (bloc) async {
        bloc.add(const SettingsLoadRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const SettingsEnabledToggled(true));
      },
      verify: (bloc) {
        expect(permissionRequester.requestCount, 1);
        expect(bloc.state.config.enabled, isTrue);
        verify(() => scheduler.syncSchedule(enabled: true)).called(1);
      },
    );

    blocTest<SettingsBloc, SettingsState>(
      'rejects reminderStartTime >= autoAbsentDeadline without saving',
      build: () => SettingsBloc(repository: repository),
      act: (bloc) async {
        bloc.add(const SettingsLoadRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          const SettingsReminderTimeChanged(ClockTime(hour: 23, minute: 45)),
        );
      },
      verify: (bloc) async {
        expect(
          bloc.state.validationError,
          SettingsValidationError.reminderAfterDeadline,
        );
        final stored = await scheduleStore.loadConfig();
        expect(stored.reminderStartTime, const ClockTime(hour: 16, minute: 0));
      },
    );

    blocTest<SettingsBloc, SettingsState>(
      'updates valid reminder/deadline, off-days, and national holidays',
      build: () => SettingsBloc(repository: repository),
      act: (bloc) async {
        bloc.add(const SettingsLoadRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          const SettingsReminderTimeChanged(ClockTime(hour: 15, minute: 30)),
        );
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          const SettingsDeadlineTimeChanged(ClockTime(hour: 22, minute: 0)),
        );
        await Future<void>.delayed(Duration.zero);
        bloc.add(const SettingsOffDayToggled(DateTime.friday));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const SettingsNationalHolidaysToggled(false));
      },
      verify: (bloc) async {
        expect(bloc.state.validationError, isNull);
        final stored = await scheduleStore.loadConfig();
        expect(stored.reminderStartTime, const ClockTime(hour: 15, minute: 30));
        expect(stored.autoAbsentDeadline, const ClockTime(hour: 22, minute: 0));
        expect(stored.offDays, {
          DateTime.friday,
          DateTime.saturday,
          DateTime.sunday,
        });
        expect(stored.checkNationalHolidays, isFalse);
      },
    );

    blocTest<SettingsBloc, SettingsState>(
      'saves location, resets to company location, and dismisses battery card',
      build: () => SettingsBloc(repository: repository),
      act: (bloc) async {
        bloc.add(const SettingsLoadRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          const SettingsLocationSaved(
            label: 'Remote Site',
            latitude: -7,
            longitude: 110,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.locationLabel, 'Remote Site');
        bloc.add(const SettingsLocationResetRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const SettingsBatteryOptimizationOpened());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const SettingsBatteryHelperDismissed());
      },
      verify: (bloc) {
        expect(bloc.state.locationLabel, defaultFakeProfile.companyAddress);
        expect(bloc.state.latitude, defaultFakeProfile.companyLatitude);
        expect(batteryLauncher.openCount, 1);
        expect(bloc.state.config.batteryHelperDismissed, isTrue);
      },
    );

    blocTest<SettingsBloc, SettingsState>(
      'emits failure on load error and resetFailed on reset error',
      setUp: () {
        mockRepo = _MockSettingsRepository();
        when(mockRepo.loadSettings).thenThrow(Exception('load failed'));
        when(mockRepo.resetToCompanyLocation)
            .thenThrow(Exception('reset failed'));
      },
      build: () => SettingsBloc(repository: mockRepo),
      act: (bloc) async {
        bloc
          ..add(const SettingsLoadRequested())
          ..add(const SettingsLocationResetRequested());
      },
      verify: (bloc) {
        expect(bloc.state.status, SettingsStatus.failure);
        expect(bloc.state.feedback, SettingsFeedback.resetFailed);
      },
    );
  });
}
