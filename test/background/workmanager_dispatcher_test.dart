import 'dart:async';
import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:auto_attendance/background/workmanager_dispatcher.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:workmanager/workmanager.dart';

class _MockWorkmanager extends Mock implements Workmanager;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('callbackDispatcher runs the scheduled check for a task', () async {
    callbackDispatcher();
    const channel =
        'dev.flutter.pigeon.workmanager_platform_interface.'
        'WorkmanagerFlutterApi.executeTask';
    final reply = Completer<ByteData?>();

    unawaited(
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel,
            const StandardMessageCodec().encodeMessage(<Object?>[
              attendanceCheckTaskName,
              null,
            ]),
            reply.complete,
          ),
    );

    final decoded = const StandardMessageCodec().decodeMessage(
      await reply.future,
    );
    expect(decoded, <Object?>[true]);
  });

  group('workmanager_dispatcher', () {
    test(
      'buildBackgroundAttendanceService wires fake implementations for dev',
      () async {
        final service = await buildBackgroundAttendanceService();

        expect(service.clock, isA<FakeClock>());
        expect(service.apiClient, isA<FakeAttendanceApiClient>());
        expect(service.locationProvider, isA<FakeLocationProvider>());
        expect(service.notifier, isA<FakeAttendanceNotifier>());
        expect(await service.runScheduledCheck(), isTrue);
      },
    );

    test(
      'buildBackgroundAttendanceService wires staging and production flavors',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('flavor_test_');
        addTearDown(() => tempDir.delete(recursive: true));

        final staging = await buildBackgroundAttendanceService(
          flavorName: 'staging',
          supportDirectory: tempDir,
        );
        expect(staging.clock, isA<SystemClock>());
        expect(staging.apiClient, isA<DryRunAttendanceApiClient>());
        expect(staging.locationProvider, isA<SavedLocationProvider>());
        expect(staging.notifier, isA<LocalAttendanceNotifier>());

        final production = await buildBackgroundAttendanceService(
          flavorName: 'production',
          supportDirectory: tempDir,
        );
        expect(production.clock, isA<SystemClock>());
        expect(production.apiClient, isA<MagangHubApiClient>());
        expect(production.locationProvider, isA<SavedLocationProvider>());
        expect(production.notifier, isA<LocalAttendanceNotifier>());
      },
    );

    test(
      'buildBackgroundAttendanceService resolves support dir via path_provider',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('pp_test_');
        addTearDown(() => tempDir.delete(recursive: true));

        const channel = MethodChannel('plugins.flutter.io/path_provider');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async => tempDir.path);
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null),
        );

        final staging = await buildBackgroundAttendanceService(
          flavorName: 'staging',
        );
        expect(staging.apiClient, isA<DryRunAttendanceApiClient>());
      },
    );

    test('buildAttendanceRepositoryForFlavor wires each flavor', () {
      expect(
        buildAttendanceRepositoryForFlavor(AppFlavor.development),
        isA<AttendanceRepository>(),
      );
      expect(
        buildAttendanceRepositoryForFlavor(AppFlavor.staging),
        isA<AttendanceRepository>(),
      );
      expect(
        buildAttendanceRepositoryForFlavor(AppFlavor.production),
        isA<AttendanceRepository>(),
      );
      expect(
        fallbackLogContent(DateTime.utc(2026)),
        isA<AttendanceLogContent>(),
      );
    });

    test('buildAuthRepositoryForFlavor wires each flavor', () {
      final tempDir = Directory.systemTemp.createTempSync('auth_wiring_test_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      expect(
        buildAuthRepositoryForFlavor(
          AppFlavor.development,
          supportDirectory: null,
        ),
        isA<FakeAuthRepository>(),
      );
      expect(
        buildAuthRepositoryForFlavor(
          AppFlavor.staging,
          supportDirectory: tempDir,
          attendanceScheduler: WorkmanagerAttendanceScheduler(
            workmanager: _MockWorkmanager(),
          ),
        ),
        isA<SiapAuthRepository>(),
      );
      expect(
        buildAuthRepositoryForFlavor(
          AppFlavor.production,
          supportDirectory: tempDir,
        ),
        isA<SiapAuthRepository>(),
      );
    });
  });
}
