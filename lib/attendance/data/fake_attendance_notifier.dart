import 'package:auto_attendance/attendance/data/attendance_notifier.dart';

typedef SentNotification = ({String title, String body});
typedef DetailedSentNotification = ({
  String title,
  String body,
  bool highPriority,
  AttendanceNotificationChannel? channel,
});

final class FakeAttendanceNotifier implements AttendanceNotifier {
  final List<SentNotification> sentNotifications = <SentNotification>[];
  final List<DetailedSentNotification> detailedNotifications =
      <DetailedSentNotification>[];

  @override
  Future<void> notify({
    required String title,
    required String body,
    bool highPriority = false,
    AttendanceNotificationChannel? channel,
  }) async {
    sentNotifications.add((title: title, body: body));
    detailedNotifications.add((
      title: title,
      body: body,
      highPriority: highPriority,
      channel: channel,
    ));
  }
}
