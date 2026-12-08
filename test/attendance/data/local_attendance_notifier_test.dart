import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin;

class _MockAndroidNotificationsPlugin extends Mock
    implements AndroidFlutterLocalNotificationsPlugin;

void main() {
  setUpAll(() {
    registerFallbackValue(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    registerFallbackValue(
      const AndroidNotificationChannel('fallback', 'Fallback'),
    );
    registerFallbackValue(const NotificationDetails());
  });

  group('LocalAttendanceNotifier', () {
    late _MockNotificationsPlugin plugin;
    late _MockAndroidNotificationsPlugin androidPlugin;
    late LocalAttendanceNotifier notifier;

    setUp(() {
      plugin = _MockNotificationsPlugin();
      androidPlugin = _MockAndroidNotificationsPlugin();

      when(
        () => plugin.initialize(
          settings: any(named: 'settings'),
          onDidReceiveNotificationResponse: any(
            named: 'onDidReceiveNotificationResponse',
          ),
          onDidReceiveBackgroundNotificationResponse: any(
            named: 'onDidReceiveBackgroundNotificationResponse',
          ),
        ),
      ).thenAnswer((_) async => true);

      when(
        () => plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(androidPlugin);

      when(() => androidPlugin.createNotificationChannel(any()))
          .thenAnswer((_) async {});

      when(() => androidPlugin.requestNotificationsPermission())
          .thenAnswer((_) async => true);

      when(
        () => plugin.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async {});

      notifier = LocalAttendanceNotifier(plugin: plugin);
    });

    test(
      'initialize configures plugin and creates all three channels once',
      () async {
        await notifier.initialize();
        await notifier.initialize();

        verify(() => plugin.initialize(settings: any(named: 'settings')))
            .called(1);

        final captured = verify(
          () => androidPlugin.createNotificationChannel(captureAny()),
        ).captured.cast<AndroidNotificationChannel>();

        expect(captured.map((c) => c.id).toList(), [
          'attendance_reminders',
          'attendance_results',
          'attendance_alerts',
        ]);
        expect(captured[0].importance, Importance.defaultImportance);
        expect(captured[1].importance, Importance.defaultImportance);
        expect(captured[2].importance, Importance.high);
      },
    );

    test('routes reminders, results, and alerts to their channels', () async {
      await notifier.notify(
        title: 'Reminder',
        body: 'Check in soon',
        channel: AttendanceNotificationChannel.reminders,
      );
      await notifier.notify(
        title: 'Success',
        body: 'Checked in',
        channel: AttendanceNotificationChannel.results,
      );
      await notifier.notify(
        title: 'Auth expired',
        body: 'Re-login required',
        highPriority: true,
      );

      final captured = verify(
        () => plugin.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: captureAny(named: 'notificationDetails'),
        ),
      ).captured.cast<NotificationDetails>();

      expect(captured, hasLength(3));
      expect(captured[0].android?.channelId, 'attendance_reminders');
      expect(captured[0].android?.importance, Importance.defaultImportance);
      expect(captured[1].android?.channelId, 'attendance_results');
      expect(captured[1].android?.importance, Importance.defaultImportance);
      expect(captured[2].android?.channelId, 'attendance_alerts');
      expect(captured[2].android?.importance, Importance.high);
      expect(captured[2].android?.priority, Priority.high);
    });

    test('requestPermission delegates to Android plugin', () async {
      final granted = await notifier.requestPermission();

      expect(granted, isTrue);
      verify(() => androidPlugin.requestNotificationsPermission()).called(1);
    });
  });
}
