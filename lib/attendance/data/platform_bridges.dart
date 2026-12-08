import 'package:auto_attendance/attendance/data/local_attendance_notifier.dart';
import 'package:flutter/services.dart';

const platformSettingsChannel = MethodChannel(
  'com.titanaprilian.auto_attendance/platform',
);

abstract interface class JsonFilePicker {
  Future<String?> pickJsonContent();
}

abstract interface class BatteryOptimizationLauncher {
  Future<bool> openBatteryOptimizationSettings();
}

abstract interface class NotificationPermissionRequester {
  Future<bool> requestPermission();
}

final class MethodChannelJsonFilePicker implements JsonFilePicker {
  const new({this._channel = platformSettingsChannel});

  final MethodChannel _channel;

  @override
  Future<String?> pickJsonContent() async {
    try {
      return await _channel.invokeMethod<String>('pickJsonFile');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

final class MethodChannelBatteryOptimizationLauncher
    implements BatteryOptimizationLauncher {
  const new({this._channel = platformSettingsChannel});

  final MethodChannel _channel;

  @override
  Future<bool> openBatteryOptimizationSettings() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'openBatteryOptimizationSettings',
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

final class LocalNotificationPermissionRequester
    implements NotificationPermissionRequester {
  new({LocalAttendanceNotifier? notifier})
    : _notifier = notifier ?? LocalAttendanceNotifier();

  final LocalAttendanceNotifier _notifier;

  @override
  Future<bool> requestPermission() async {
    final granted = await _notifier.requestPermission();
    return granted ?? true;
  }
}

final class FakeJsonFilePicker implements JsonFilePicker {
  new({this.nextContent});

  String? nextContent;
  int pickCount = 0;

  @override
  Future<String?> pickJsonContent() async {
    pickCount += 1;
    return nextContent;
  }
}

final class FakeBatteryOptimizationLauncher
    implements BatteryOptimizationLauncher {
  new({this.result = true});

  bool result;
  int openCount = 0;

  @override
  Future<bool> openBatteryOptimizationSettings() async {
    openCount += 1;
    return result;
  }
}

final class FakeNotificationPermissionRequester
    implements NotificationPermissionRequester {
  new({this.granted = true});

  bool granted;
  int requestCount = 0;

  @override
  Future<bool> requestPermission() async {
    requestCount += 1;
    return granted;
  }
}
