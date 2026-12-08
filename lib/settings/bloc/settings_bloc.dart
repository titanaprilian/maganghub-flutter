import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/settings/data/settings_repository.dart';
import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';

part 'settings_event.dart';
part 'settings_state.dart';

class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  new({required this._repository}) : super(const SettingsState()) {
    on<SettingsLoadRequested>(_onLoadRequested);
    on<SettingsEnabledToggled>(_onEnabledToggled);
    on<SettingsReminderTimeChanged>(_onReminderTimeChanged);
    on<SettingsDeadlineTimeChanged>(_onDeadlineTimeChanged);
    on<SettingsOffDayToggled>(_onOffDayToggled);
    on<SettingsNationalHolidaysToggled>(_onNationalHolidaysToggled);
    on<SettingsLocationSaved>(_onLocationSaved);
    on<SettingsLocationResetRequested>(_onLocationResetRequested);
    on<SettingsBatteryOptimizationOpened>(_onBatteryOptimizationOpened);
    on<SettingsBatteryHelperDismissed>(_onBatteryHelperDismissed);
  }

  final SettingsRepository _repository;

  Future<void> _onLoadRequested(
    SettingsLoadRequested event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(status: SettingsStatus.loading));
    try {
      final snapshot = await _repository.loadSettings();
      emit(
        state.copyWith(
          status: SettingsStatus.loaded,
          config: snapshot.config,
          locationLabel: snapshot.locationLabel,
          latitude: snapshot.latitude,
          longitude: snapshot.longitude,
          clearValidationError: true,
          clearFeedback: true,
        ),
      );
    } on Exception {
      emit(state.copyWith(status: SettingsStatus.failure));
    }
  }

  Future<void> _onEnabledToggled(
    SettingsEnabledToggled event,
    Emitter<SettingsState> emit,
  ) async {
    var granted = state.notificationPermissionGranted;
    if (event.enabled) {
      granted = await _repository.requestNotificationPermission();
    }
    final nextConfig = state.config.copyWith(enabled: event.enabled);
    await _repository.saveScheduleConfig(nextConfig);
    emit(
      state.copyWith(
        config: nextConfig,
        notificationPermissionGranted: granted,
        clearValidationError: true,
        feedback: SettingsFeedback.saved,
      ),
    );
  }

  Future<void> _onReminderTimeChanged(
    SettingsReminderTimeChanged event,
    Emitter<SettingsState> emit,
  ) async {
    final candidate = state.config.copyWith(reminderStartTime: event.time);
    await _saveIfValidWindow(candidate, emit);
  }

  Future<void> _onDeadlineTimeChanged(
    SettingsDeadlineTimeChanged event,
    Emitter<SettingsState> emit,
  ) async {
    final candidate = state.config.copyWith(autoAbsentDeadline: event.time);
    await _saveIfValidWindow(candidate, emit);
  }

  Future<void> _saveIfValidWindow(
    ScheduleConfig candidate,
    Emitter<SettingsState> emit,
  ) async {
    if (!candidate.isValidTimeWindow) {
      emit(
        state.copyWith(
          validationError: SettingsValidationError.reminderAfterDeadline,
          clearFeedback: true,
        ),
      );
      return;
    }
    await _repository.saveScheduleConfig(candidate);
    emit(
      state.copyWith(
        config: candidate,
        clearValidationError: true,
        feedback: SettingsFeedback.saved,
      ),
    );
  }

  Future<void> _onOffDayToggled(
    SettingsOffDayToggled event,
    Emitter<SettingsState> emit,
  ) async {
    final nextOffDays = {...state.config.offDays};
    if (!nextOffDays.remove(event.weekday)) {
      nextOffDays.add(event.weekday);
    }
    final nextConfig = state.config.copyWith(offDays: nextOffDays);
    await _repository.saveScheduleConfig(nextConfig);
    emit(
      state.copyWith(
        config: nextConfig,
        clearValidationError: true,
        feedback: SettingsFeedback.saved,
      ),
    );
  }

  Future<void> _onNationalHolidaysToggled(
    SettingsNationalHolidaysToggled event,
    Emitter<SettingsState> emit,
  ) async {
    final nextConfig = state.config.copyWith(
      checkNationalHolidays: event.enabled,
    );
    await _repository.saveScheduleConfig(nextConfig);
    emit(
      state.copyWith(
        config: nextConfig,
        clearValidationError: true,
        feedback: SettingsFeedback.saved,
      ),
    );
  }

  Future<void> _onLocationSaved(
    SettingsLocationSaved event,
    Emitter<SettingsState> emit,
  ) async {
    await _repository.saveLocation(
      label: event.label.trim(),
      latitude: event.latitude,
      longitude: event.longitude,
    );
    emit(
      state.copyWith(
        locationLabel: event.label.trim(),
        latitude: event.latitude,
        longitude: event.longitude,
        clearValidationError: true,
        feedback: SettingsFeedback.saved,
      ),
    );
  }

  Future<void> _onLocationResetRequested(
    SettingsLocationResetRequested event,
    Emitter<SettingsState> emit,
  ) async {
    try {
      final reset = await _repository.resetToCompanyLocation();
      emit(
        state.copyWith(
          locationLabel: reset.locationLabel,
          latitude: reset.latitude,
          longitude: reset.longitude,
          clearValidationError: true,
          feedback: SettingsFeedback.locationReset,
        ),
      );
    } on Exception {
      emit(state.copyWith(feedback: SettingsFeedback.resetFailed));
    }
  }

  Future<void> _onBatteryOptimizationOpened(
    SettingsBatteryOptimizationOpened event,
    Emitter<SettingsState> emit,
  ) async {
    await _repository.openBatteryOptimizationSettings();
  }

  Future<void> _onBatteryHelperDismissed(
    SettingsBatteryHelperDismissed event,
    Emitter<SettingsState> emit,
  ) async {
    final nextConfig = state.config.copyWith(batteryHelperDismissed: true);
    await _repository.saveScheduleConfig(nextConfig);
    emit(state.copyWith(config: nextConfig));
  }
}
