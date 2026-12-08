import 'package:auto_attendance/attendance/data/clock.dart';

final class FakeClock implements Clock {
  new([DateTime? initialTime])
    : currentTime = initialTime ?? DateTime.utc(2026, 1, 1, 8);

  DateTime currentTime;

  @override
  DateTime now() => currentTime;
}
