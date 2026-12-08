part of 'attendance_bloc.dart';

enum AttendanceViewStatus { initial, loading, loaded, failure }

@immutable
final class AttendanceState {
  const new({
    this.viewStatus = AttendanceViewStatus.initial,
    this.record = const AttendanceRecord(status: AttendanceStatus.unknown),
  });

  final AttendanceViewStatus viewStatus;
  final AttendanceRecord record;

  AttendanceState copyWith({
    AttendanceViewStatus? viewStatus,
    AttendanceRecord? record,
  }) {
    return AttendanceState(
      viewStatus: viewStatus ?? this.viewStatus,
      record: record ?? this.record,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttendanceState &&
          other.viewStatus == viewStatus &&
          other.record == record;

  @override
  int get hashCode => Object.hash(viewStatus, record);
}
