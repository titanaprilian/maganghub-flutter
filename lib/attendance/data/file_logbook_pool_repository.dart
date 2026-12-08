import 'dart:convert';
import 'dart:io';

import 'package:auto_attendance/attendance/data/clock.dart';
import 'package:auto_attendance/attendance/data/logbook_entry.dart';
import 'package:auto_attendance/attendance/data/logbook_pool_repository.dart';

final class _SystemClock implements Clock {
  const new();

  @override
  DateTime now() => DateTime.now();
}

final class FileLogbookPoolRepository implements LogbookPoolRepository {
  new({required this.storageFile, Clock? clock})
    : _clock = clock ?? const _SystemClock();

  final File storageFile;
  final Clock _clock;
  int _idSequence = 0;

  String _generateId() =>
      '${_clock.now().microsecondsSinceEpoch}-${++_idSequence}';

  Future<LogbookPoolState> _readState() async {
    if (!storageFile.existsSync()) {
      return const LogbookPoolState();
    }
    final raw = await storageFile.readAsString();
    if (raw.trim().isEmpty) {
      return const LogbookPoolState();
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Logbook pool storage must be a JSON object.',
      );
    }
    return LogbookPoolState.fromJson(decoded);
  }

  Future<void> _writeState(LogbookPoolState state) async {
    await storageFile.parent.create(recursive: true);
    final tempFile = File('${storageFile.path}.tmp');
    await tempFile.writeAsString(jsonEncode(state.toJson()), flush: true);
    await tempFile.rename(storageFile.path);
  }

  @override
  Future<List<LogbookEntry>> loadEntries() async =>
      (await _readState()).entries;

  @override
  Future<LogbookEntry> addEntry({
    required String activityLog,
    required String lessonLearned,
    required String obstacles,
  }) async {
    final state = await _readState();
    final (nextState, entry) = state.addEntry(
      id: _generateId(),
      activityLog: activityLog,
      lessonLearned: lessonLearned,
      obstacles: obstacles,
    );
    await _writeState(nextState);
    return entry;
  }

  @override
  Future<LogbookEntry?> updateEntry(LogbookEntry entry) async {
    final state = await _readState();
    final (nextState, updated) = state.updateEntry(entry);
    if (updated != null) {
      await _writeState(nextState);
    }
    return updated;
  }

  @override
  Future<bool> deleteEntry(String id) async {
    final state = await _readState();
    final (nextState, deleted) = state.deleteEntry(id);
    if (deleted) {
      await _writeState(nextState);
    }
    return deleted;
  }

  @override
  Future<List<LogbookEntry>> reorderEntries(List<String> orderedIds) async {
    final state = await _readState();
    final nextState = state.reorderEntries(orderedIds);
    await _writeState(nextState);
    return nextState.entries;
  }

  @override
  Future<LogbookEntry?> peekNext() async => (await _readState()).peekNext();

  @override
  Future<LogbookRotationResult> markCurrentUsed() async {
    final state = await _readState();
    final (nextState, result) = state.markCurrentUsed(_clock.now());
    if (result.usedEntry != null) {
      await _writeState(nextState);
    }
    return result;
  }

  @override
  Future<LogbookImportResult> importFromJson(
    String rawJson, {
    LogbookImportMode mode = LogbookImportMode.append,
  }) async {
    final state = await _readState();
    final (nextState, result) = state.importFromJson(
      rawJson,
      generateId: _generateId,
      mode: mode,
    );
    if (result is LogbookImportSuccess) {
      await _writeState(nextState);
    }
    return result;
  }
}
