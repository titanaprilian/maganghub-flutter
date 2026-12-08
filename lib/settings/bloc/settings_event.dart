part of 'settings_bloc.dart';

@immutable
sealed class SettingsEvent {
  const new();
}

final class SettingsLoadRequested extends SettingsEvent {
  const new();
}

final class SettingsEnabledToggled extends SettingsEvent {
  const new(this.enabled);

  final bool enabled;
}

final class SettingsReminderTimeChanged extends SettingsEvent {
  const new(this.time);

  final ClockTime time;
}

final class SettingsDeadlineTimeChanged extends SettingsEvent {
  const new(this.time);

  final ClockTime time;
}

final class SettingsOffDayToggled extends SettingsEvent {
  const new(this.weekday);

  final int weekday;
}

final class SettingsNationalHolidaysToggled extends SettingsEvent {
  const new(this.enabled);

  final bool enabled;
}

final class SettingsLocationSaved extends SettingsEvent {
  const new({
    required this.label,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  final double latitude;
  final double longitude;
}

final class SettingsLocationResetRequested extends SettingsEvent {
  const new();
}

final class SettingsBatteryOptimizationOpened extends SettingsEvent {
  const new();
}

final class SettingsBatteryHelperDismissed extends SettingsEvent {
  const new();
}
