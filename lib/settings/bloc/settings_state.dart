part of 'settings_bloc.dart';

enum SettingsStatus { initial, loading, loaded, failure }

enum SettingsValidationError { reminderAfterDeadline }

enum SettingsFeedback { saved, locationReset, resetFailed }

@immutable
final class SettingsState {
  const new({
    this.status = SettingsStatus.initial,
    this.config = const ScheduleConfig(),
    this.locationLabel = '',
    this.latitude,
    this.longitude,
    this.notificationPermissionGranted,
    this.validationError,
    this.feedback,
  });

  final SettingsStatus status;
  final ScheduleConfig config;
  final String locationLabel;
  final double? latitude;
  final double? longitude;
  final bool? notificationPermissionGranted;
  final SettingsValidationError? validationError;
  final SettingsFeedback? feedback;

  SettingsState copyWith({
    SettingsStatus? status,
    ScheduleConfig? config,
    String? locationLabel,
    double? latitude,
    double? longitude,
    bool? notificationPermissionGranted,
    SettingsValidationError? validationError,
    bool clearValidationError = false,
    SettingsFeedback? feedback,
    bool clearFeedback = false,
  }) {
    return SettingsState(
      status: status ?? this.status,
      config: config ?? this.config,
      locationLabel: locationLabel ?? this.locationLabel,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      notificationPermissionGranted:
          notificationPermissionGranted ?? this.notificationPermissionGranted,
      validationError: clearValidationError
          ? null
          : (validationError ?? this.validationError),
      feedback: clearFeedback ? null : (feedback ?? this.feedback),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SettingsState &&
          other.status == status &&
          other.config == config &&
          other.locationLabel == locationLabel &&
          other.latitude == latitude &&
          other.longitude == longitude &&
          other.notificationPermissionGranted ==
              notificationPermissionGranted &&
          other.validationError == validationError &&
          other.feedback == feedback;

  @override
  int get hashCode => Object.hash(
    status,
    config,
    locationLabel,
    latitude,
    longitude,
    notificationPermissionGranted,
    validationError,
    feedback,
  );
}
