part of 'attendance_bloc.dart';

sealed class AttendanceEvent {
  const new();
}

final class AttendanceStatusRequested extends AttendanceEvent {
  const new();
}
