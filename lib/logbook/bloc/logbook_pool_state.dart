part of 'logbook_pool_bloc.dart';

enum LogbookPoolStatus { initial, loading, loaded, failure }

@immutable
final class LogbookImportPreview {
  const new({
    required this.rawJson,
    required this.mode,
    required this.parsedCount,
    required this.errors,
  });

  final String rawJson;
  final LogbookImportMode mode;
  final int parsedCount;
  final List<LogbookImportError> errors;

  bool get canImport => parsedCount > 0 && errors.isEmpty;

  LogbookImportPreview copyWith({
    String? rawJson,
    LogbookImportMode? mode,
    int? parsedCount,
    List<LogbookImportError>? errors,
  }) {
    return LogbookImportPreview(
      rawJson: rawJson ?? this.rawJson,
      mode: mode ?? this.mode,
      parsedCount: parsedCount ?? this.parsedCount,
      errors: errors ?? this.errors,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LogbookImportPreview &&
          other.rawJson == rawJson &&
          other.mode == mode &&
          other.parsedCount == parsedCount &&
          _itemsEqual(other.errors, errors);

  @override
  int get hashCode =>
      Object.hash(rawJson, mode, parsedCount, Object.hashAll(errors));
}

@immutable
final class LogbookManagerState {
  const new({
    this.status = LogbookPoolStatus.initial,
    this.entries = const [],
    this.nextEntryId,
    this.importPreview,
    this.importSuccessCount,
  });

  final LogbookPoolStatus status;
  final List<LogbookEntry> entries;
  final String? nextEntryId;
  final LogbookImportPreview? importPreview;
  final int? importSuccessCount;

  LogbookManagerState copyWith({
    LogbookPoolStatus? status,
    List<LogbookEntry>? entries,
    String? nextEntryId,
    bool clearNextEntryId = false,
    LogbookImportPreview? importPreview,
    bool clearImportPreview = false,
    int? importSuccessCount,
    bool clearImportSuccessCount = false,
  }) {
    return LogbookManagerState(
      status: status ?? this.status,
      entries: entries ?? this.entries,
      nextEntryId: clearNextEntryId ? null : (nextEntryId ?? this.nextEntryId),
      importPreview: clearImportPreview
          ? null
          : (importPreview ?? this.importPreview),
      importSuccessCount: clearImportSuccessCount
          ? null
          : (importSuccessCount ?? this.importSuccessCount),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LogbookManagerState &&
          other.status == status &&
          _itemsEqual(other.entries, entries) &&
          other.nextEntryId == nextEntryId &&
          other.importPreview == importPreview &&
          other.importSuccessCount == importSuccessCount;

  @override
  int get hashCode => Object.hash(
    status,
    Object.hashAll(entries),
    nextEntryId,
    importPreview,
    importSuccessCount,
  );
}

bool _itemsEqual<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
