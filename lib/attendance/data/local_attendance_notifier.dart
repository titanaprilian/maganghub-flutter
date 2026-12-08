import 'package:auto_attendance/attendance/data/attendance_notifier.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

final class LocalAttendanceNotifier implements AttendanceNotifier {
  new({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  int _sequence = 0;

  static AttendanceNotificationChannel resolveChannel({
    required bool highPriority,
    AttendanceNotificationChannel? channel,
  }) =>
      channel ??
      (highPriority
          ? AttendanceNotificationChannel.alerts
          : AttendanceNotificationChannel.results);

  Future<void> initialize() async {
    if (_initialized) return;

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: settings);

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      for (final channel in AttendanceNotificationChannel.values) {
        await android.createNotificationChannel(
          AndroidNotificationChannel(
            channel.id,
            channel.name,
            description: channel.description,
            importance: channel.highPriority
                ? Importance.high
                : Importance.defaultImportance,
          ),
        );
      }
    }

    _initialized = true;
  }

  Future<bool?> requestPermission() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission();
  }

  @override
  Future<void> notify({
    required String title,
    required String body,
    bool highPriority = false,
    AttendanceNotificationChannel? channel,
  }) async {
    await initialize();

    final target = resolveChannel(highPriority: highPriority, channel: channel);
    final id = (target.index * 1000) + (_sequence++ % 1000);

    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          target.id,
          target.name,
          channelDescription: target.description,
          importance: target.highPriority
              ? Importance.high
              : Importance.defaultImportance,
          priority: target.highPriority
              ? Priority.high
              : Priority.defaultPriority,
        ),
      ),
    );
  }
}
