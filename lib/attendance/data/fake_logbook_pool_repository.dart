import 'package:auto_attendance/attendance/data/clock.dart';
import 'package:auto_attendance/attendance/data/fake_clock.dart';
import 'package:auto_attendance/attendance/data/logbook_entry.dart';
import 'package:auto_attendance/attendance/data/logbook_pool_repository.dart';

final class FakeLogbookPoolRepository implements LogbookPoolRepository {
  new({Clock? clock, LogbookPoolState initialState = const LogbookPoolState()})
    : _clock = clock ?? FakeClock(),
      _state = initialState;

  final Clock _clock;
  LogbookPoolState _state;
  int _nextId = 0;

  String _generateId() => 'fake-logbook-${++_nextId}';

  @override
  Future<List<LogbookEntry>> loadEntries() async => _state.entries;

  @override
  Future<LogbookEntry> addEntry({
    required String activityLog,
    required String lessonLearned,
    required String obstacles,
  }) async {
    final (nextState, entry) = _state.addEntry(
      id: _generateId(),
      activityLog: activityLog,
      lessonLearned: lessonLearned,
      obstacles: obstacles,
    );
    _state = nextState;
    return entry;
  }

  @override
  Future<LogbookEntry?> updateEntry(LogbookEntry entry) async {
    final (nextState, updated) = _state.updateEntry(entry);
    _state = nextState;
    return updated;
  }

  @override
  Future<bool> deleteEntry(String id) async {
    final (nextState, deleted) = _state.deleteEntry(id);
    _state = nextState;
    return deleted;
  }

  @override
  Future<List<LogbookEntry>> reorderEntries(List<String> orderedIds) async {
    _state = _state.reorderEntries(orderedIds);
    return _state.entries;
  }

  @override
  Future<LogbookEntry?> peekNext() async => _state.peekNext();

  @override
  Future<LogbookRotationResult> markCurrentUsed() async {
    final (nextState, result) = _state.markCurrentUsed(_clock.now());
    _state = nextState;
    return result;
  }

  @override
  Future<LogbookImportResult> importFromJson(
    String rawJson, {
    LogbookImportMode mode = LogbookImportMode.append,
  }) async {
    final (nextState, result) = _state.importFromJson(
      rawJson,
      generateId: _generateId,
      mode: mode,
    );
    _state = nextState;
    return result;
  }
}
