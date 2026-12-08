import 'package:auto_attendance/background/workmanager_dispatcher.dart';
import 'package:workmanager/workmanager.dart';

const attendanceCheckUniqueName = 'auto_attendance.periodic_check';

abstract interface class AttendanceScheduler {
  Future<void> syncSchedule({required bool enabled});
  Future<void> registerPeriodicCheck();
  Future<void> cancelPeriodicCheck();
}

final class WorkmanagerAttendanceScheduler implements AttendanceScheduler {
  new({
    Workmanager? workmanager,
    this.uniqueName = attendanceCheckUniqueName,
    this.taskName = attendanceCheckTaskName,
  }) : _workmanager = workmanager ?? Workmanager();

  final Workmanager _workmanager;
  final String uniqueName;
  final String taskName;

  @override
  Future<void> syncSchedule({required bool enabled}) =>
      enabled ? registerPeriodicCheck() : cancelPeriodicCheck();

  @override
  Future<void> registerPeriodicCheck() => _workmanager.registerPeriodicTask(
    uniqueName,
    taskName,
    frequency: const Duration(minutes: 15),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    constraints: Constraints(networkType: NetworkType.connected),
    backoffPolicy: BackoffPolicy.exponential,
    backoffPolicyDelay: const Duration(minutes: 1),
  );

  @override
  Future<void> cancelPeriodicCheck() =>
      _workmanager.cancelByUniqueName(uniqueName);
}

final class NoopAttendanceScheduler implements AttendanceScheduler {
  const new();

  @override
  Future<void> cancelPeriodicCheck() async {}

  @override
  Future<void> registerPeriodicCheck() async {}

  @override
  Future<void> syncSchedule({required bool enabled}) async {}
}
