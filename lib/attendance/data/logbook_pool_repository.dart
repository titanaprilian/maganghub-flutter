import 'package:auto_attendance/attendance/data/logbook_entry.dart';

abstract interface class LogbookPoolRepository {
  Future<List<LogbookEntry>> loadEntries();

  Future<LogbookEntry> addEntry({
    required String activityLog,
    required String lessonLearned,
    required String obstacles,
  });

  Future<LogbookEntry?> updateEntry(LogbookEntry entry);

  Future<bool> deleteEntry(String id);

  Future<List<LogbookEntry>> reorderEntries(List<String> orderedIds);

  Future<LogbookEntry?> peekNext();

  Future<LogbookRotationResult> markCurrentUsed();

  Future<LogbookImportResult> importFromJson(
    String rawJson, {
    LogbookImportMode mode = LogbookImportMode.append,
  });
}
