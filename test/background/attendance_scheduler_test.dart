import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:auto_attendance/background/workmanager_dispatcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:workmanager/workmanager.dart';

class _MockWorkmanager extends Mock implements Workmanager;

void main() {
  setUpAll(() {
    registerFallbackValue(ExistingPeriodicWorkPolicy.update);
    registerFallbackValue(BackoffPolicy.exponential);
    registerFallbackValue(Constraints(networkType: NetworkType.connected));
  });

  group('WorkmanagerAttendanceScheduler', () {
    late _MockWorkmanager workmanager;
    late WorkmanagerAttendanceScheduler scheduler;

    setUp(() {
      workmanager = _MockWorkmanager();
      when(
        () => workmanager.registerPeriodicTask(
          any(),
          any(),
          frequency: any(named: 'frequency'),
          flexInterval: any(named: 'flexInterval'),
          inputData: any(named: 'inputData'),
          initialDelay: any(named: 'initialDelay'),
          constraints: any(named: 'constraints'),
          existingWorkPolicy: any(named: 'existingWorkPolicy'),
          backoffPolicy: any(named: 'backoffPolicy'),
          backoffPolicyDelay: any(named: 'backoffPolicyDelay'),
          tag: any(named: 'tag'),
          foregroundServiceConfig: any(named: 'foregroundServiceConfig'),
        ),
      ).thenAnswer((_) async {});
      when(() => workmanager.cancelByUniqueName(any()))
          .thenAnswer((_) async {});

      scheduler = WorkmanagerAttendanceScheduler(workmanager: workmanager);
    });

    test('defaults to Workmanager singleton when omitted', () {
      expect(WorkmanagerAttendanceScheduler(), isNotNull);
    });

    test('registerPeriodicCheck schedules 15-minute connected task', () async {
      await scheduler.registerPeriodicCheck();

      final captured = verify(
        () => workmanager.registerPeriodicTask(
          attendanceCheckUniqueName,
          attendanceCheckTaskName,
          frequency: const Duration(minutes: 15),
          existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
          constraints: captureAny(named: 'constraints'),
          backoffPolicy: BackoffPolicy.exponential,
          backoffPolicyDelay: const Duration(minutes: 1),
        ),
      ).captured;

      final constraints = captured.single as Constraints;
      expect(constraints.networkType, NetworkType.connected);
    });

    test('cancelPeriodicCheck cancels by uniqueName', () async {
      await scheduler.cancelPeriodicCheck();

      verify(() => workmanager.cancelByUniqueName(attendanceCheckUniqueName))
          .called(1);
    });

    test(
      'syncSchedule registers when enabled and cancels when disabled',
      () async {
        await scheduler.syncSchedule(enabled: true);
        verify(
          () => workmanager.registerPeriodicTask(
            attendanceCheckUniqueName,
            attendanceCheckTaskName,
            frequency: const Duration(minutes: 15),
            existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
            constraints: any(named: 'constraints'),
            backoffPolicy: BackoffPolicy.exponential,
            backoffPolicyDelay: const Duration(minutes: 1),
          ),
        ).called(1);

        await scheduler.syncSchedule(enabled: false);
        verify(() => workmanager.cancelByUniqueName(attendanceCheckUniqueName))
            .called(1);
      },
    );
  });
}
