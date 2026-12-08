part of 'attendance_bloc.dart';

enum AttendanceViewStatus { initial, loading, loaded, failure }

@immutable
final class AttendanceState {
  const new({
    this.viewStatus = AttendanceViewStatus.initial,
    this.record = const AttendanceRecord(status: AttendanceStatus.unknown),
    this.scheduleConfig = const ScheduleConfig(),
    this.nextLogbookEntry,
    this.recentHistory = const [],
  });

  final AttendanceViewStatus viewStatus;
  final AttendanceRecord record;
  final ScheduleConfig scheduleConfig;
  final LogbookEntry? nextLogbookEntry;
  final List<CheckRunLogEntry> recentHistory;

  AttendanceState copyWith({
    AttendanceViewStatus? viewStatus,
    AttendanceRecord? record,
    ScheduleConfig? scheduleConfig,
    LogbookEntry? nextLogbookEntry,
    bool clearNextLogbookEntry = false,
    List<CheckRunLogEntry>? recentHistory,
  }) {
    return AttendanceState(
      viewStatus: viewStatus ?? this.viewStatus,
      record: record ?? this.record,
      scheduleConfig: scheduleConfig ?? this.scheduleConfig,
      nextLogbookEntry: clearNextLogbookEntry
          ? null
          : (nextLogbookEntry ?? this.nextLogbookEntry),
      recentHistory: recentHistory ?? this.recentHistory,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttendanceState &&
          other.viewStatus == viewStatus &&
          other.record == record &&
          other.scheduleConfig == scheduleConfig &&
          other.nextLogbookEntry == nextLogbookEntry &&
          _historyEquals(other.recentHistory, recentHistory);

  static bool _historyEquals(
    List<CheckRunLogEntry> a,
    List<CheckRunLogEntry> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    viewStatus,
    record,
    scheduleConfig,
    nextLogbookEntry,
    Object.hashAll(recentHistory),
  );
}
