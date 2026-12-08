import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Platform bridges', () {
    const channel = platformSettingsChannel;

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test(
      'MethodChannelJsonFilePicker handles content, null, and errors',
      () async {
        const picker = MethodChannelJsonFilePicker();

        // MissingPluginException when no handler is registered.
        expect(await picker.pickJsonContent(), isNull);

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'pickJsonFile') return '[]';
              return null;
            });
        expect(await picker.pickJsonContent(), '[]');

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              throw PlatformException(code: 'picker_busy');
            });
        expect(await picker.pickJsonContent(), isNull);
      },
    );

    test(
      'MethodChannelBatteryOptimizationLauncher handles bool and errors',
      () async {
        const launcher = MethodChannelBatteryOptimizationLauncher();

        expect(await launcher.openBatteryOptimizationSettings(), isFalse);

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'openBatteryOptimizationSettings') return true;
              return null;
            });
        expect(await launcher.openBatteryOptimizationSettings(), isTrue);

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              throw PlatformException(code: 'error');
            });
        expect(await launcher.openBatteryOptimizationSettings(), isFalse);
      },
    );

    test(
      'LocalNotificationPermissionRequester delegates to notifier',
      () async {
        registerFallbackValue(
          const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          ),
        );
        final plugin = _MockNotificationsPlugin();
        when(() => plugin.initialize(settings: any(named: 'settings')))
            .thenAnswer((_) async => true);
        when(
          plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >,
        ).thenReturn(null);
        final notifier = LocalAttendanceNotifier(plugin: plugin);
        final requester = LocalNotificationPermissionRequester(
          notifier: notifier,
        );
        expect(await requester.requestPermission(), isTrue);
      },
    );
  });
}
