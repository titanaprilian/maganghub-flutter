import 'package:flutter/foundation.dart';

@immutable
final class ClockTime implements Comparable<ClockTime> {
  const new({required this.hour, required this.minute})
    : assert(hour >= 0 && hour <= 23, 'hour must be 0..23'),
      assert(minute >= 0 && minute <= 59, 'minute must be 0..59');

  final int hour;
  final int minute;

  int get totalMinutes => hour * 60 + minute;

  String format() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  bool operator <(ClockTime other) => totalMinutes < other.totalMinutes;
  bool operator >=(ClockTime other) => totalMinutes >= other.totalMinutes;

  @override
  int compareTo(ClockTime other) => totalMinutes.compareTo(other.totalMinutes);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClockTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);
}

@immutable
final class ScheduleConfig {
  const new({
    this.enabled = true,
    this.reminderStartTime = const ClockTime(hour: 16, minute: 0),
    this.reminderIntervalMinutes = 60,
    this.autoAbsentDeadline = const ClockTime(hour: 23, minute: 30),
    this.offDays = const {DateTime.saturday, DateTime.sunday},
    this.checkNationalHolidays = true,
  }) : assert(reminderIntervalMinutes > 0, 'interval must be positive');

  final bool enabled;
  final ClockTime reminderStartTime;
  final int reminderIntervalMinutes;
  final ClockTime autoAbsentDeadline;
  final Set<int> offDays;
  final bool checkNationalHolidays;

  static const Map<String, int> _weekdayByName = {
    'monday': DateTime.monday,
    'senin': DateTime.monday,
    'tuesday': DateTime.tuesday,
    'selasa': DateTime.tuesday,
    'wednesday': DateTime.wednesday,
    'rabu': DateTime.wednesday,
    'thursday': DateTime.thursday,
    'kamis': DateTime.thursday,
    'friday': DateTime.friday,
    'jumat': DateTime.friday,
    'saturday': DateTime.saturday,
    'sabtu': DateTime.saturday,
    'sunday': DateTime.sunday,
    'minggu': DateTime.sunday,
  };

  static Set<int> parseOffDays(Iterable<String> dayNames) {
    final parsed = <int>{};
    for (final raw in dayNames) {
      final weekday = _weekdayByName[raw.trim().toLowerCase()];
      if (weekday != null) parsed.add(weekday);
    }
    return Set.unmodifiable(parsed);
  }
}
