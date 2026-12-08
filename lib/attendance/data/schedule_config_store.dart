import 'dart:convert';
import 'dart:io';

import 'package:auto_attendance/attendance/data/schedule_config.dart';

abstract interface class ScheduleConfigStore {
  Future<ScheduleConfig> loadConfig();

  Future<void> saveConfig(ScheduleConfig config);
}

final class FileScheduleConfigStore implements ScheduleConfigStore {
  const new({required this.storageFile});

  final File storageFile;

  @override
  Future<ScheduleConfig> loadConfig() async {
    if (!storageFile.existsSync()) return const ScheduleConfig();
    final raw = await storageFile.readAsString();
    if (raw.trim().isEmpty) return const ScheduleConfig();
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Schedule config must be a JSON object.');
    }
    return ScheduleConfig.fromJson(decoded);
  }

  @override
  Future<void> saveConfig(ScheduleConfig config) async {
    await storageFile.parent.create(recursive: true);
    final temp = File('${storageFile.path}.tmp');
    await temp.writeAsString(jsonEncode(config.toJson()), flush: true);
    await temp.rename(storageFile.path);
  }
}

final class FakeScheduleConfigStore implements ScheduleConfigStore {
  new({ScheduleConfig initialConfig = const ScheduleConfig()})
    : _config = initialConfig;

  ScheduleConfig _config;

  @override
  Future<ScheduleConfig> loadConfig() async => _config;

  @override
  Future<void> saveConfig(ScheduleConfig config) async {
    _config = config;
  }
}
