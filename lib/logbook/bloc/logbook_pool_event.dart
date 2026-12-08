part of 'logbook_pool_bloc.dart';

@immutable
sealed class LogbookPoolEvent {
  const new();
}

final class LogbookPoolLoadRequested extends LogbookPoolEvent {
  const new();
}

final class LogbookPoolEntryAdded extends LogbookPoolEvent {
  const new({
    required this.activityLog,
    required this.lessonLearned,
    required this.obstacles,
  });

  final String activityLog;
  final String lessonLearned;
  final String obstacles;
}

final class LogbookPoolEntryUpdated extends LogbookPoolEvent {
  const new(this.entry);

  final LogbookEntry entry;
}

final class LogbookPoolEntryDeleted extends LogbookPoolEvent {
  const new(this.id);

  final String id;
}

final class LogbookPoolEntriesReordered extends LogbookPoolEvent {
  const new({required this.oldIndex, required this.newIndex});

  final int oldIndex;
  final int newIndex;
}

final class LogbookPoolImportJsonChanged extends LogbookPoolEvent {
  const new({required this.rawJson, this.mode});

  final String rawJson;
  final LogbookImportMode? mode;
}

final class LogbookPoolImportModeChanged extends LogbookPoolEvent {
  const new(this.mode);

  final LogbookImportMode mode;
}

final class LogbookPoolImportFilePicked extends LogbookPoolEvent {
  const new();
}

final class LogbookPoolImportConfirmed extends LogbookPoolEvent {
  const new();
}

final class LogbookPoolImportCleared extends LogbookPoolEvent {
  const new();
}
