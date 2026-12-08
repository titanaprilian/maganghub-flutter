import 'dart:async';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/background/workmanager_dispatcher.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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
      'buildBackgroundAttendanceService wires fake implementations',
      () async {
        final service = buildBackgroundAttendanceService();

        expect(service.clock, isA<FakeClock>());
        expect(service.apiClient, isA<FakeAttendanceApiClient>());
        expect(service.locationProvider, isA<FakeLocationProvider>());
        expect(service.notifier, isA<FakeAttendanceNotifier>());
        expect(await service.runScheduledCheck(), isTrue);
      },
    );
  });
}
