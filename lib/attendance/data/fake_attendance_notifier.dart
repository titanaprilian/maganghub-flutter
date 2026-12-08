import 'package:auto_attendance/attendance/data/attendance_notifier.dart';

typedef SentNotification = ({String title, String body});

final class FakeAttendanceNotifier implements AttendanceNotifier {
  final List<SentNotification> sentNotifications = <SentNotification>[];

  @override
  Future<void> notify({required String title, required String body}) async {
    sentNotifications.add((title: title, body: body));
  }
}
