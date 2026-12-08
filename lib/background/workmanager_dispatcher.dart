import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/data/profile_settings_store.dart';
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
  var config = const ScheduleConfig();
  if (dir != null) {
    config = await FileScheduleConfigStore(
      storageFile: File('${dir.path}/schedule_config.json'),
    ).loadConfig();
    final profile = await FileProfileSettingsStore(
      storageFile: File('${dir.path}/profile_settings.json'),
    ).readSettings();
    if (profile != null &&
        profile.offDaysCustomized &&
        profile.offDays.isNotEmpty) {
      config = config.copyWith(offDays: profile.offDays);
    }
  }
  return buildAttendanceServiceForFlavor(
    flavor,
    supportDirectory: dir,
    config: config,
  );
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    final service = await buildBackgroundAttendanceService();
    return await service.runScheduledCheck();
  });
}
