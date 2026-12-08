import 'dart:convert';

import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:flutter/foundation.dart';

@immutable
final class LogbookEntry {
  const new({
    required this.id,
    required this.activityLog,
    required this.lessonLearned,
    required this.obstacles,
    this.usedCount = 0,
    this.lastUsedAt,
  });

  factory fromJson(Map<String, dynamic> json) {
    final lastUsedRaw = json['last_used_at'];
    return LogbookEntry(
      id: json['id'] as String,
      activityLog: json['activity_log'] as String,
      lessonLearned: json['lesson_learned'] as String,
      obstacles: json['obstacles'] as String,
      usedCount: (json['used_count'] as num?)?.toInt() ?? 0,
      lastUsedAt: lastUsedRaw is String ? DateTime.tryParse(lastUsedRaw) : null,
    );
  }

  final String id;
  final String activityLog;
  final String lessonLearned;
  final String obstacles;
  final int usedCount;
  final DateTime? lastUsedAt;

  AttendanceLogContent toContent() => AttendanceLogContent(
    activityLog: activityLog,
    lessonLearned: lessonLearned,
    obstacles: obstacles,
  );

  LogbookEntry copyWith({
    String? activityLog,
    String? lessonLearned,
    String? obstacles,
    int? usedCount,
    DateTime? lastUsedAt,
  }) {
    return LogbookEntry(
      id: id,
      activityLog: activityLog ?? this.activityLog,
      lessonLearned: lessonLearned ?? this.lessonLearned,
      obstacles: obstacles ?? this.obstacles,
      usedCount: usedCount ?? this.usedCount,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'activity_log': activityLog,
    'lesson_learned': lessonLearned,
    'obstacles': obstacles,
    'used_count': usedCount,
    'last_used_at': lastUsedAt?.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LogbookEntry &&
          other.id == id &&
          other.activityLog == activityLog &&
          other.lessonLearned == lessonLearned &&
          other.obstacles == obstacles &&
          other.usedCount == usedCount &&
          other.lastUsedAt == lastUsedAt;

  @override
  int get hashCode => Object.hash(
    id,
    activityLog,
    lessonLearned,
    obstacles,
    usedCount,
    lastUsedAt,
  );
}

@immutable
final class LogbookRotationResult {
  const new({
    required this.usedEntry,
    required this.nextEntry,
    required this.wrapped,
    required this.cursorIndex,
  });

  final LogbookEntry? usedEntry;
  final LogbookEntry? nextEntry;
  final bool wrapped;
  final int cursorIndex;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LogbookRotationResult &&
          other.usedEntry == usedEntry &&
          other.nextEntry == nextEntry &&
          other.wrapped == wrapped &&
          other.cursorIndex == cursorIndex;

  @override
  int get hashCode => Object.hash(usedEntry, nextEntry, wrapped, cursorIndex);
}

enum LogbookImportMode { append, replace }

@immutable
final class LogbookImportError {
  const new({required this.message, this.index, this.field});

  final int? index;
  final String? field;
  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LogbookImportError &&
          other.index == index &&
          other.field == field &&
          other.message == message;

  @override
  int get hashCode => Object.hash(index, field, message);
}

sealed class LogbookImportResult {
  const new();
}

@immutable
final class LogbookImportSuccess extends LogbookImportResult {
  const new({required this.importedCount, required this.totalCount});

  final int importedCount;
  final int totalCount;
}

@immutable
final class LogbookImportFailure extends LogbookImportResult {
  const new({required this.errors});

  final List<LogbookImportError> errors;
}

sealed class LogbookParseResult {
  const new();
}

final class LogbookParsedEntries extends LogbookParseResult {
  const new({required this.entries});

  final List<LogbookEntry> entries;
}

final class LogbookParseErrors extends LogbookParseResult {
  const new({required this.errors});

  final List<LogbookImportError> errors;
}

abstract final class LogbookPoolParser {
  static const _requiredFields = [
    'activity_log',
    'lesson_learned',
    'obstacles',
  ];

  static LogbookParseResult parse(
    String rawJson, {
    required String Function() generateId,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (error) {
      return LogbookParseErrors(
        errors: [LogbookImportError(message: 'Invalid JSON: ${error.message}')],
      );
    }

    if (decoded is! List<Object?>) {
      return const LogbookParseErrors(
        errors: [
          LogbookImportError(
            message: 'Expected a JSON array of logbook entries.',
          ),
        ],
      );
    }

    if (decoded.isEmpty) {
      return const LogbookParseErrors(
        errors: [
          LogbookImportError(
            message: 'Logbook pool JSON array must not be empty.',
          ),
        ],
      );
    }

    final entries = <LogbookEntry>[];
    final errors = <LogbookImportError>[];

    for (var i = 0; i < decoded.length; i++) {
      final item = decoded[i];
      if (item is! Map<Object?, Object?>) {
        errors.add(
          LogbookImportError(index: i, message: 'Entry must be a JSON object.'),
        );
        continue;
      }

      final values = <String, String>{};
      var hasFieldError = false;
      for (final field in _requiredFields) {
        final rawValue = item[field];
        if (rawValue is! String || rawValue.trim().isEmpty) {
          errors.add(
            LogbookImportError(
              index: i,
              field: field,
              message: '$field must be a non-empty string.',
            ),
          );
          hasFieldError = true;
        } else {
          values[field] = rawValue.trim();
        }
      }

      if (!hasFieldError) {
        entries.add(
          LogbookEntry(
            id: generateId(),
            activityLog: values['activity_log']!,
            lessonLearned: values['lesson_learned']!,
            obstacles: values['obstacles']!,
          ),
        );
      }
    }

    if (errors.isNotEmpty) {
      return LogbookParseErrors(errors: List.unmodifiable(errors));
    }

    return LogbookParsedEntries(entries: List.unmodifiable(entries));
  }
}

@immutable
final class LogbookPoolState {
  const new({this.entries = const [], this.cursor = 0});

  factory fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'];
    final entries = rawEntries is List<Object?>
        ? rawEntries
              .whereType<Map<String, dynamic>>()
              .map(LogbookEntry.fromJson)
              .toList(growable: false)
        : const <LogbookEntry>[];
    final rawCursor = (json['cursor'] as num?)?.toInt() ?? 0;
    final cursor = _clampCursor(rawCursor, entries.length);
    return LogbookPoolState(
      entries: List.unmodifiable(entries),
      cursor: cursor,
    );
  }

  final List<LogbookEntry> entries;
  final int cursor;

  LogbookEntry? peekNext() => entries.isEmpty ? null : entries[cursor];

  (LogbookPoolState, LogbookEntry) addEntry({
    required String id,
    required String activityLog,
    required String lessonLearned,
    required String obstacles,
  }) {
    final entry = LogbookEntry(
      id: id,
      activityLog: activityLog,
      lessonLearned: lessonLearned,
      obstacles: obstacles,
    );
    final updated = List<LogbookEntry>.unmodifiable([...entries, entry]);
    return (
      LogbookPoolState(
        entries: updated,
        cursor: _clampCursor(cursor, updated.length),
      ),
      entry,
    );
  }

  (LogbookPoolState, LogbookEntry?) updateEntry(LogbookEntry entry) {
    final index = entries.indexWhere((item) => item.id == entry.id);
    if (index == -1) return (this, null);
    final updated = [...entries];
    updated[index] = entry;
    return (
      LogbookPoolState(entries: List.unmodifiable(updated), cursor: cursor),
      entry,
    );
  }

  (LogbookPoolState, bool) deleteEntry(String id) {
    final index = entries.indexWhere((item) => item.id == id);
    if (index == -1) return (this, false);
    final updated = [...entries]..removeAt(index);
    if (updated.isEmpty) {
      return (const LogbookPoolState(), true);
    }

    var nextCursor = cursor;
    if (index < cursor) {
      nextCursor = cursor - 1;
    } else if (index == cursor && cursor >= updated.length) {
      nextCursor = 0;
    }

    return (
      LogbookPoolState(
        entries: List.unmodifiable(updated),
        cursor: _clampCursor(nextCursor, updated.length),
      ),
      true,
    );
  }

  LogbookPoolState reorderEntries(List<String> orderedIds) {
    if (entries.isEmpty) return this;
    final currentId = entries[cursor].id;
    final byId = {for (final entry in entries) entry.id: entry};

    final reordered = <LogbookEntry>[];
    final seen = <String>{};
    for (final id in orderedIds) {
      final entry = byId[id];
      if (entry != null && seen.add(id)) {
        reordered.add(entry);
      }
    }
    for (final entry in entries) {
      if (seen.add(entry.id)) {
        reordered.add(entry);
      }
    }

    final newCursor = reordered.indexWhere((entry) => entry.id == currentId);
    return LogbookPoolState(
      entries: List.unmodifiable(reordered),
      cursor: newCursor == -1 ? 0 : newCursor,
    );
  }

  (LogbookPoolState, LogbookRotationResult) markCurrentUsed(DateTime now) {
    if (entries.isEmpty) {
      return (
        this,
        const LogbookRotationResult(
          usedEntry: null,
          nextEntry: null,
          wrapped: false,
          cursorIndex: 0,
        ),
      );
    }

    final current = entries[cursor];
    final updatedCurrent = current.copyWith(
      usedCount: current.usedCount + 1,
      lastUsedAt: now.toUtc(),
    );
    final updatedEntries = [...entries];
    updatedEntries[cursor] = updatedCurrent;

    final nextIndex = cursor + 1;
    final wrapped = nextIndex >= updatedEntries.length;
    final nextCursor = wrapped ? 0 : nextIndex;
    final nextState = LogbookPoolState(
      entries: List.unmodifiable(updatedEntries),
      cursor: nextCursor,
    );

    return (
      nextState,
      LogbookRotationResult(
        usedEntry: updatedCurrent,
        nextEntry: nextState.entries[nextCursor],
        wrapped: wrapped,
        cursorIndex: nextCursor,
      ),
    );
  }

  (LogbookPoolState, LogbookImportResult) importFromJson(
    String rawJson, {
    required String Function() generateId,
    LogbookImportMode mode = LogbookImportMode.append,
  }) {
    final parsed = LogbookPoolParser.parse(rawJson, generateId: generateId);
    switch (parsed) {
      case LogbookParseErrors(:final errors):
        return (this, LogbookImportFailure(errors: errors));
      case LogbookParsedEntries(:final entries):
        final nextState = applyImport(entries, mode: mode);
        return (
          nextState,
          LogbookImportSuccess(
            importedCount: entries.length,
            totalCount: nextState.entries.length,
          ),
        );
    }
  }

  LogbookPoolState applyImport(
    List<LogbookEntry> imported, {
    required LogbookImportMode mode,
  }) {
    switch (mode) {
      case LogbookImportMode.append:
        final merged = List<LogbookEntry>.unmodifiable([
          ...entries,
          ...imported,
        ]);
        return LogbookPoolState(
          entries: merged,
          cursor: _clampCursor(cursor, merged.length),
        );
      case LogbookImportMode.replace:
        return LogbookPoolState(entries: List.unmodifiable(imported));
    }
  }

  Map<String, Object?> toJson() => {
    'cursor': cursor,
    'entries': entries.map((entry) => entry.toJson()).toList(growable: false),
  };

  static int _clampCursor(int cursor, int length) {
    if (length == 0 || cursor < 0 || cursor >= length) return 0;
    return cursor;
  }
}
