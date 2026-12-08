import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/attendance_notifier.dart';
import 'package:auto_attendance/attendance/data/auth_exceptions.dart';
import 'package:auto_attendance/attendance/data/clock.dart';
import 'package:auto_attendance/attendance/data/daily_check_state.dart';
import 'package:auto_attendance/attendance/data/holiday_provider.dart';
import 'package:auto_attendance/attendance/data/location_provider.dart';
import 'package:auto_attendance/attendance/data/logbook_pool_repository.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:auto_attendance/attendance/data/schedule_config.dart';

class AttendanceService {
  const new({
    required this.clock,
    required this.apiClient,
    required this.locationProvider,
    required this.notifier,
    required this.holidayProvider,
    required this.logbookPool,
    required this.stateStore,
    this.config = const ScheduleConfig(),
  });

  final Clock clock;
  final AttendanceApiClient apiClient;
  final LocationProvider locationProvider;
  final AttendanceNotifier notifier;
  final HolidayProvider holidayProvider;
  final LogbookPoolRepository logbookPool;
  final DailyCheckStateStore stateStore;
  final ScheduleConfig config;

  static DateTime toWib(DateTime instant) =>
      instant.toUtc().add(const Duration(hours: 7));

  static String formatWibDate(DateTime wib) {
    final year = wib.year.toString().padLeft(4, '0');
    final month = wib.month.toString().padLeft(2, '0');
    final day = wib.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Future<bool> runScheduledCheck() async {
    if (!config.enabled || await stateStore.isAuthReLoginRequired()) {
      return true;
    }

    final now = clock.now();
    final wib = toWib(now);
    final today = formatWibDate(wib);
    final dayState = await stateStore.loadDay(today);

    if (config.offDays.contains(wib.weekday)) {
      await _recordOutcome(
        dayState,
        now,
        CheckRunOutcome.skipped,
        'Weekly off-day',
      );
      return true;
    }

    final currentTime = ClockTime(hour: wib.hour, minute: wib.minute);
    if (currentTime < config.reminderStartTime) {
      return true;
    }

    final AttendanceRecord todayStatus;
    try {
      todayStatus = await apiClient.fetchTodayStatus(now: now);
    } on AuthCredentialsException catch (e) {
      return await _handleAuthFailure(dayState, now, e);
    } on Object catch (e) {
      await _recordOutcome(dayState, now, CheckRunOutcome.error, '$e');
      return false;
    }

    if (todayStatus.status == AttendanceStatus.checkedIn) {
      await _recordOutcome(
        dayState,
        now,
        CheckRunOutcome.skipped,
        'Already checked in',
      );
      return true;
    }

    final holiday = await _findNationalHolidayFailOpen(today);
    if (holiday != null) {
      await _recordOutcome(
        dayState,
        now,
        CheckRunOutcome.skipped,
        'National holiday: ${holiday.name}',
      );
      return true;
    }

    if (currentTime >= config.autoAbsentDeadline) {
      return await _submitAutoAttendance(now: now, dayState: dayState);
    }

    return await _sendReminderIfDue(
      now: now,
      currentTime: currentTime,
      dayState: dayState,
    );
  }

  Future<Holiday?> _findNationalHolidayFailOpen(String wibDate) async {
    if (!config.checkNationalHolidays) return null;
    try {
      return await holidayProvider.findNationalHoliday(wibDate);
    } on Object {
      // Fail-open on holiday fetch error, matching auto-absen-maganghub.
      return null;
    }
  }

  Future<bool> _submitAutoAttendance({
    required DateTime now,
    required DailyCheckState dayState,
  }) async {
    final entry = await logbookPool.peekNext();
    if (entry == null) {
      await notifier.notify(
        title: 'Auto-absen gagal',
        body: 'Logbook pool empty — cannot auto-submit',
        highPriority: true,
        channel: AttendanceNotificationChannel.alerts,
      );
      await _recordOutcome(
        dayState,
        now,
        CheckRunOutcome.error,
        'Logbook pool empty',
      );
      return true;
    }

    final location = await locationProvider.currentLocation();
    try {
      final record = await apiClient.submitCheckIn(
        now: now,
        location: location,
        logContent: entry.toContent(),
      );
      if (record.isDryRun) {
        await _recordOutcome(
          dayState,
          now,
          CheckRunOutcome.dryRun,
          'Dry-run check-in simulated',
        );
        return true;
      }
      await _completeSubmission(dayState, now);
      return true;
    } on MagangHubApiException catch (e) {
      if (e.statusCode == 409) {
        await _completeSubmission(dayState, now);
        return true;
      }
      await _recordOutcome(dayState, now, CheckRunOutcome.error, '$e');
      return false;
    } on AuthCredentialsException catch (e) {
      return await _handleAuthFailure(dayState, now, e);
    } on Object catch (e) {
      await _recordOutcome(dayState, now, CheckRunOutcome.error, '$e');
      return false;
    }
  }

  Future<void> _completeSubmission(
    DailyCheckState dayState,
    DateTime now,
  ) async {
    final rotation = await logbookPool.markCurrentUsed();
    final wrapNotice = rotation.wrapped
        ? ' Logbook pool cycled back to the start.'
        : '';
    await notifier.notify(
      title: 'Absen MagangHub berhasil',
      body: 'Auto-absen tercatat untuk ${dayState.date}.$wrapNotice',
      channel: AttendanceNotificationChannel.results,
    );
    await stateStore.saveDay(
      dayState.appendEntry(
        CheckRunLogEntry(
          timestamp: now,
          outcome: CheckRunOutcome.submitted,
          message: 'Auto-submitted$wrapNotice',
        ),
        autoSubmittedAt: now,
      ),
    );
  }

  Future<bool> _sendReminderIfDue({
    required DateTime now,
    required ClockTime currentTime,
    required DailyCheckState dayState,
  }) async {
    final startMinutes = config.reminderStartTime.totalMinutes;
    final elapsed = currentTime.totalMinutes - startMinutes;
    final slotIndex = elapsed ~/ config.reminderIntervalMinutes;
    final currentSlot =
        startMinutes + slotIndex * config.reminderIntervalMinutes;

    if (dayState.lastRemindedSlot != currentSlot) {
      final deadline = config.autoAbsentDeadline.format();
      await notifier.notify(
        title: 'Pengingat Absen MagangHub',
        body:
            'Belum absen MagangHub hari ini — '
            'auto-absen akan berjalan pukul $deadline',
        channel: AttendanceNotificationChannel.reminders,
      );
      await stateStore.saveDay(
        dayState.appendEntry(
          CheckRunLogEntry(
            timestamp: now,
            outcome: CheckRunOutcome.reminded,
            message: 'Reminder slot $currentSlot',
          ),
          lastRemindedSlot: currentSlot,
        ),
      );
    }
    return true;
  }

  Future<bool> _handleAuthFailure(
    DailyCheckState dayState,
    DateTime now,
    AuthCredentialsException error,
  ) async {
    await stateStore.setAuthReLoginRequired(true);
    await notifier.notify(
      title: 'Sesi MagangHub kedaluwarsa',
      body: 'Silakan login ulang ke SIAPkerja untuk melanjutkan auto-absen.',
      highPriority: true,
      channel: AttendanceNotificationChannel.alerts,
    );
    await _recordOutcome(dayState, now, CheckRunOutcome.error, '$error');
    return true;
  }

  Future<void> _recordOutcome(
    DailyCheckState dayState,
    DateTime now,
    CheckRunOutcome outcome,
    String message,
  ) {
    return stateStore.saveDay(
      dayState.appendEntry(
        CheckRunLogEntry(timestamp: now, outcome: outcome, message: message),
      ),
    );
  }
}
