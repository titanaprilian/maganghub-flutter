import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

const attendanceCheckTaskName = 'auto_attendance.scheduled_check';

Future<AttendanceService> buildBackgroundAttendanceService({
  String? flavorName,
  Directory? supportDirectory,
}) async {
  final flavor = AppFlavor.fromName(flavorName ?? appFlavor);
  final dir = flavor == AppFlavor.development
      ? null
      : (supportDirectory ?? await getApplicationSupportDirectory());
  return buildAttendanceServiceForFlavor(flavor, supportDirectory: dir);
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    final service = await buildBackgroundAttendanceService();
    return await service.runScheduledCheck();
  });
}
