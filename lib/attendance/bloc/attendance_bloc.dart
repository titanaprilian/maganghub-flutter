import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/attendance_repository.dart';
import 'package:auto_attendance/attendance/data/clock.dart';
import 'package:auto_attendance/attendance/data/daily_check_state.dart';
import 'package:auto_attendance/attendance/data/logbook_entry.dart';
import 'package:auto_attendance/attendance/data/logbook_pool_repository.dart';
import 'package:auto_attendance/attendance/data/schedule_config.dart';
import 'package:auto_attendance/attendance/data/schedule_config_store.dart';
import 'package:auto_attendance/attendance/service/attendance_service.dart';
import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';

part 'attendance_event.dart';
part 'attendance_state.dart';

class AttendanceBloc extends Bloc<AttendanceEvent, AttendanceState> {
  new({
    required this._repository,
    this._logbookPoolRepository,
    this._scheduleConfigStore,
    this._dailyCheckStateStore,
    Clock? clock,
  }) : _clock = clock ?? const SystemClock(),
       super(const AttendanceState()) {
    on<AttendanceStatusRequested>(_onStatusRequested);
  }

  final AttendanceRepository _repository;
  final LogbookPoolRepository? _logbookPoolRepository;
  final ScheduleConfigStore? _scheduleConfigStore;
  final DailyCheckStateStore? _dailyCheckStateStore;
  final Clock _clock;

  Future<void> _onStatusRequested(
    AttendanceStatusRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    emit(state.copyWith(viewStatus: AttendanceViewStatus.loading));
    try {
      final record = await _repository.fetchTodayStatus();
      final scheduleConfig = _scheduleConfigStore != null
          ? await _scheduleConfigStore.loadConfig()
          : state.scheduleConfig;
      final nextLogbookEntry = _logbookPoolRepository != null
          ? await _logbookPoolRepository.peekNext()
          : null;
      final todayWib = AttendanceService.formatWibDate(
        AttendanceService.toWib(_clock.now()),
      );
      final recentHistory = _dailyCheckStateStore != null
          ? (await _dailyCheckStateStore.loadDay(todayWib)).history
          : state.recentHistory;
      emit(
        state.copyWith(
          viewStatus: AttendanceViewStatus.loaded,
          record: record,
          scheduleConfig: scheduleConfig,
          nextLogbookEntry: nextLogbookEntry,
          clearNextLogbookEntry: nextLogbookEntry == null,
          recentHistory: recentHistory,
        ),
      );
    } on Exception {
      emit(state.copyWith(viewStatus: AttendanceViewStatus.failure));
    }
  }
}
