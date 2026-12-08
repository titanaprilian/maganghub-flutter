import 'dart:convert';
import 'dart:io';

import 'package:auto_attendance/attendance/data/daily_check_state.dart';

final class FileDailyCheckStateStore implements DailyCheckStateStore {
  const new({required this.storageFile});

  final File storageFile;

  Future<Map<String, dynamic>> _readRoot() async {
    if (!storageFile.existsSync()) return <String, dynamic>{};
    final raw = await storageFile.readAsString();
    if (raw.trim().isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Daily check state must be a JSON object.');
    }
    return decoded;
  }

  Future<void> _writeRoot(Map<String, dynamic> root) async {
    await storageFile.parent.create(recursive: true);
    final temp = File('${storageFile.path}.tmp');
    await temp.writeAsString(jsonEncode(root), flush: true);
    await temp.rename(storageFile.path);
  }

  @override
  Future<bool> isAuthReLoginRequired() async =>
      (await _readRoot())['auth_requires_re_login'] as bool? ?? false;

  @override
  Future<void> setAuthReLoginRequired(bool value) async {
    final root = await _readRoot();
    root['auth_requires_re_login'] = value;
    await _writeRoot(root);
  }

  @override
  Future<DailyCheckState> loadDay(String wibDate) async {
    final root = await _readRoot();
    final days = root['days'];
    if (days is! Map<String, dynamic>) return DailyCheckState(date: wibDate);
    final day = days[wibDate];
    if (day is! Map<String, dynamic>) return DailyCheckState(date: wibDate);
    return DailyCheckState.fromJson(wibDate, day);
  }

  @override
  Future<void> saveDay(DailyCheckState state) async {
    final root = await _readRoot();
    final rawDays = root['days'];
    final days = rawDays is Map<String, dynamic>
        ? Map<String, dynamic>.from(rawDays)
        : <String, dynamic>{};
    days[state.date] = state.toJson();
    root['days'] = days;
    await _writeRoot(root);
  }
}
