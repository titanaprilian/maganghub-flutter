import 'dart:async';
import 'dart:developer';

import 'package:auto_attendance/app/app.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/background/workmanager_dispatcher.dart';
import 'package:bloc/bloc.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

class const AppBlocObserver() extends BlocObserver {
  @override
  void onChange(BlocBase<dynamic> bloc, Change<dynamic> change) {
    super.onChange(bloc, change);
    log('onChange(${bloc.runtimeType}, $change)');
  }

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    log('onError(${bloc.runtimeType}, $error, $stackTrace)');
    super.onError(bloc, error, stackTrace);
  }
}

Future<void> bootstrap(
  FutureOr<Widget> Function() builder, {
  Future<void> Function()? onInitialized,
}) async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    log(details.exceptionAsString(), stackTrace: details.stack);
  };

  Bloc.observer = const AppBlocObserver();

  await Workmanager().initialize(callbackDispatcher);
  if (onInitialized != null) {
    await onInitialized();
  }

  runApp(await builder());
}

Future<void> bootstrapFlavor(AppFlavor flavor) async {
  final repository = buildAttendanceRepositoryForFlavor(flavor);
  await bootstrap(
    () async {
      final supportDir = flavor == AppFlavor.development
          ? null
          : await getApplicationSupportDirectory();
      final authRepository = buildAuthRepositoryForFlavor(
        flavor,
        supportDirectory: supportDir,
      );
      final logbookPoolRepository = buildLogbookPoolRepositoryForFlavor(
        flavor,
        supportDirectory: supportDir,
      );
      final scheduleConfigStore = buildScheduleConfigStoreForFlavor(
        flavor,
        supportDirectory: supportDir,
      );
      final dailyCheckStateStore = buildDailyCheckStateStoreForFlavor(
        flavor,
        supportDirectory: supportDir,
      );
      final settingsRepository = buildSettingsRepositoryForFlavor(
        flavor,
        supportDirectory: supportDir,
      );
      return App(
        attendanceRepository: repository,
        authRepository: authRepository,
        logbookPoolRepository: logbookPoolRepository,
        scheduleConfigStore: scheduleConfigStore,
        dailyCheckStateStore: dailyCheckStateStore,
        settingsRepository: settingsRepository,
        jsonFilePicker: const MethodChannelJsonFilePicker(),
        clock: flavor == AppFlavor.development
            ? FakeClock()
            : const SystemClock(),
      );
    },
    onInitialized: () async {
      await LocalAttendanceNotifier().requestPermission();
    },
  );
}
