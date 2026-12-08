import 'package:flutter/foundation.dart';

@immutable
final class ClockTime implements Comparable<ClockTime> {
  const new({required this.hour, required this.minute})
    : assert(hour >= 0 && hour <= 23, 'hour must be 0..23'),
      assert(minute >= 0 && minute <= 59, 'minute must be 0..59');

  factory fromJson(Map<String, dynamic> json) {
    return ClockTime(
      hour: (json['hour'] as num?)?.toInt() ?? 0,
      minute: (json['minute'] as num?)?.toInt() ?? 0,
    );
  }

  final int hour;
  final int minute;

  int get totalMinutes => hour * 60 + minute;

  String format() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  Map<String, Object?> toJson() => {'hour': hour, 'minute': minute};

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
    this.batteryHelperDismissed = false,
  }) : assert(reminderIntervalMinutes > 0, 'interval must be positive');

  factory fromJson(Map<String, dynamic> json) {
    final reminderJson = json['reminder_start_time'];
    final deadlineJson = json['auto_absent_deadline'];
    final rawOffDays = json['off_days'];
    final offDays = rawOffDays is List
        ? Set<int>.unmodifiable(
            rawOffDays.whereType<num>().map((day) => day.toInt()),
          )
        : const {DateTime.saturday, DateTime.sunday};
    return ScheduleConfig(
      enabled: json['enabled'] as bool? ?? true,
      reminderStartTime: reminderJson is Map<String, dynamic>
          ? ClockTime.fromJson(reminderJson)
          : const ClockTime(hour: 16, minute: 0),
      reminderIntervalMinutes:
          (json['reminder_interval_minutes'] as num?)?.toInt() ?? 60,
      autoAbsentDeadline: deadlineJson is Map<String, dynamic>
          ? ClockTime.fromJson(deadlineJson)
          : const ClockTime(hour: 23, minute: 30),
      offDays: offDays,
      checkNationalHolidays: json['check_national_holidays'] as bool? ?? true,
      batteryHelperDismissed:
          json['battery_helper_dismissed'] as bool? ?? false,
    );
  }

  final bool enabled;
  final ClockTime reminderStartTime;
  final int reminderIntervalMinutes;
  final ClockTime autoAbsentDeadline;
  final Set<int> offDays;
  final bool checkNationalHolidays;
  final bool batteryHelperDismissed;

  bool get isValidTimeWindow => reminderStartTime < autoAbsentDeadline;

  ScheduleConfig copyWith({
    bool? enabled,
    ClockTime? reminderStartTime,
    int? reminderIntervalMinutes,
    ClockTime? autoAbsentDeadline,
    Set<int>? offDays,
    bool? checkNationalHolidays,
    bool? batteryHelperDismissed,
  }) {
    return ScheduleConfig(
      enabled: enabled ?? this.enabled,
      reminderStartTime: reminderStartTime ?? this.reminderStartTime,
      reminderIntervalMinutes:
          reminderIntervalMinutes ?? this.reminderIntervalMinutes,
      autoAbsentDeadline: autoAbsentDeadline ?? this.autoAbsentDeadline,
      offDays: offDays != null ? Set<int>.unmodifiable(offDays) : this.offDays,
      checkNationalHolidays:
          checkNationalHolidays ?? this.checkNationalHolidays,
      batteryHelperDismissed:
          batteryHelperDismissed ?? this.batteryHelperDismissed,
    );
  }

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'reminder_start_time': reminderStartTime.toJson(),
    'reminder_interval_minutes': reminderIntervalMinutes,
    'auto_absent_deadline': autoAbsentDeadline.toJson(),
    'off_days': offDays.toList()..sort(),
    'check_national_holidays': checkNationalHolidays,
    'battery_helper_dismissed': batteryHelperDismissed,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleConfig &&
          other.enabled == enabled &&
          other.reminderStartTime == reminderStartTime &&
          other.reminderIntervalMinutes == reminderIntervalMinutes &&
          other.autoAbsentDeadline == autoAbsentDeadline &&
          setEquals(other.offDays, offDays) &&
          other.checkNationalHolidays == checkNationalHolidays &&
          other.batteryHelperDismissed == batteryHelperDismissed;

  @override
  int get hashCode => Object.hash(
    enabled,
    reminderStartTime,
    reminderIntervalMinutes,
    autoAbsentDeadline,
    Object.hashAll(offDays.toList()..sort()),
    checkNationalHolidays,
    batteryHelperDismissed,
  );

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
