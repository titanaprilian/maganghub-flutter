import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/attendance_repository.dart';
import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';

part 'attendance_event.dart';
part 'attendance_state.dart';

class AttendanceBloc extends Bloc<AttendanceEvent, AttendanceState> {
  new({required this._repository}) : super(const AttendanceState()) {
    on<AttendanceStatusRequested>(_onStatusRequested);
  }

  final AttendanceRepository _repository;

  Future<void> _onStatusRequested(
    AttendanceStatusRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    emit(state.copyWith(viewStatus: AttendanceViewStatus.loading));
    try {
      final record = await _repository.fetchTodayStatus();
      emit(
        state.copyWith(viewStatus: AttendanceViewStatus.loaded, record: record),
      );
    } on Exception {
      emit(state.copyWith(viewStatus: AttendanceViewStatus.failure));
    }
  }
}
