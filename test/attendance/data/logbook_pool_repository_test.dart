import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LogbookEntry', () {
    test('round-trips JSON and converts to AttendanceLogContent', () {
      final usedAt = DateTime.utc(2026, 12, 8, 8, 30);
      final entry = LogbookEntry(
        id: 'entry-1',
        activityLog: 'Implemented feature X',
        lessonLearned: 'Learned Dart 3.14 patterns',
        obstacles: 'None',
        usedCount: 2,
        lastUsedAt: usedAt,
      );

      final decoded = LogbookEntry.fromJson(entry.toJson());
      expect(decoded, entry);
      expect(decoded.hashCode, entry.hashCode);

      final content = entry.toContent();
      expect(content.activityLog, 'Implemented feature X');
      expect(content.lessonLearned, 'Learned Dart 3.14 patterns');
      expect(content.obstacles, 'None');
    });

    test('copyWith updates only provided fields', () {
      const entry = LogbookEntry(
        id: 'entry-1',
        activityLog: 'A',
        lessonLearned: 'L',
        obstacles: 'O',
      );
      final updated = entry.copyWith(activityLog: 'A2', usedCount: 1);

      expect(updated.id, 'entry-1');
      expect(updated.activityLog, 'A2');
      expect(updated.lessonLearned, 'L');
      expect(updated.obstacles, 'O');
      expect(updated.usedCount, 1);
      expect(updated.lastUsedAt, isNull);
    });

    test(
      'LogbookRotationResult and LogbookImportError support value equality',
      () {
        final suffix = DateTime.now().year.toString();
        final e = LogbookEntry(
          id: '1-$suffix',
          activityLog: 'A',
          lessonLearned: 'L',
          obstacles: 'O',
        );
        final r1 = LogbookRotationResult(
          usedEntry: e,
          nextEntry: e,
          wrapped: true,
          cursorIndex: 0,
        );
        final r2 = LogbookRotationResult(
          usedEntry: e,
          nextEntry: e,
          wrapped: true,
          cursorIndex: 0,
        );
        expect(r1, r2);
        expect(r1.hashCode, r2.hashCode);
        expect(
          r1,
          isNot(
            LogbookRotationResult(
              usedEntry: e,
              nextEntry: e,
              wrapped: false,
              cursorIndex: 1,
            ),
          ),
        );

        final err1 = LogbookImportError(
          index: 0,
          field: 'activity_log-$suffix',
          message: 'Required',
        );
        final err2 = LogbookImportError(
          index: 0,
          field: 'activity_log-$suffix',
          message: 'Required',
        );
        expect(err1, err2);
        expect(err1.hashCode, err2.hashCode);
        expect(
          err1,
          isNot(
            LogbookImportError(
              index: 1,
              field: 'activity_log-$suffix',
              message: 'Required',
            ),
          ),
        );
      },
    );
  });

  group('LogbookPoolParser', () {
    test('parses valid logs_pool.json array', () {
      const raw = '''
[
  {
    "activity_log": "Built unit tests",
    "lesson_learned": "TDD catches edge cases",
    "obstacles": "None"
  },
  {
    "activity_log": "Reviewed PR",
    "lesson_learned": "Keep diffs small",
    "obstacles": "Flaky emulator"
  }
]
''';
      var seq = 0;
      final result = LogbookPoolParser.parse(
        raw,
        generateId: () => 'id-${++seq}',
      );

      expect(result, isA<LogbookParsedEntries>());
      final entries = (result as LogbookParsedEntries).entries;
      expect(entries, hasLength(2));
      expect(entries[0].id, 'id-1');
      expect(entries[0].activityLog, 'Built unit tests');
      expect(entries[0].lessonLearned, 'TDD catches edge cases');
      expect(entries[0].obstacles, 'None');
      expect(entries[1].id, 'id-2');
      expect(entries[1].obstacles, 'Flaky emulator');
    });

    test('returns structured error on invalid JSON syntax', () {
      final result = LogbookPoolParser.parse(
        '{not valid json',
        generateId: () => 'id-1',
      );

      expect(result, isA<LogbookParseErrors>());
      final errors = (result as LogbookParseErrors).errors;
      expect(errors, hasLength(1));
      expect(errors.first.index, isNull);
      expect(errors.first.field, isNull);
    });

    test('returns structured error when root is not a JSON array', () {
      final result = LogbookPoolParser.parse(
        '{"activity_log": "A"}',
        generateId: () => 'id-1',
      );

      expect(result, isA<LogbookParseErrors>());
      final errors = (result as LogbookParseErrors).errors;
      expect(errors, hasLength(1));
      expect(errors.first.index, isNull);
    });

    test('returns structured error on empty JSON array', () {
      final result = LogbookPoolParser.parse('[]', generateId: () => 'id-1');

      expect(result, isA<LogbookParseErrors>());
      final errors = (result as LogbookParseErrors).errors;
      expect(errors, hasLength(1));
    });

    test('returns per-item field errors for missing or blank fields', () {
      const raw = '''
[
  "not-an-object",
  {
    "activity_log": "   ",
    "lesson_learned": 123,
    "obstacles": "Valid"
  }
]
''';
      final result = LogbookPoolParser.parse(raw, generateId: () => 'id-1');

      expect(result, isA<LogbookParseErrors>());
      final errors = (result as LogbookParseErrors).errors;
      expect(errors, hasLength(3));
      expect(errors[0].index, 0);
      expect(errors[1].index, 1);
      expect(errors[1].field, 'activity_log');
      expect(errors[2].index, 1);
      expect(errors[2].field, 'lesson_learned');
    });
  });

  runRepositoryContractTests(
    name: 'FakeLogbookPoolRepository',
    createRepo: (clock) => FakeLogbookPoolRepository(clock: clock),
  );

  late Directory tempDir;
  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('logbook_pool_test_');
  });
  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  runRepositoryContractTests(
    name: 'FileLogbookPoolRepository',
    createRepo: (clock) => FileLogbookPoolRepository(
      storageFile: File('${tempDir.path}/logbook_pool.json'),
      clock: clock,
    ),
  );

  group('FileLogbookPoolRepository cross-isolate persistence', () {
    test(
      're-reads persisted state from disk across separate repository instances',
      () async {
        final file = File('${tempDir.path}/shared_pool.json');
        final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
        final uiRepo = FileLogbookPoolRepository(
          storageFile: file,
          clock: clock,
        );
        final backgroundRepo = FileLogbookPoolRepository(
          storageFile: file,
          clock: clock,
        );

        await uiRepo.addEntry(
          activityLog: 'Task 1',
          lessonLearned: 'Lesson 1',
          obstacles: 'None',
        );
        await uiRepo.addEntry(
          activityLog: 'Task 2',
          lessonLearned: 'Lesson 2',
          obstacles: 'None',
        );

        final firstPeek = await backgroundRepo.peekNext();
        expect(firstPeek?.activityLog, 'Task 1');

        final rotation = await backgroundRepo.markCurrentUsed();
        expect(rotation.usedEntry?.activityLog, 'Task 1');
        expect(rotation.usedEntry?.usedCount, 1);
        expect(rotation.usedEntry?.lastUsedAt, DateTime.utc(2026, 12, 8, 9));
        expect(rotation.wrapped, isFalse);

        // UI instance re-reads updated cursor and metadata without stale cache.
        final uiNext = await uiRepo.peekNext();
        expect(uiNext?.activityLog, 'Task 2');
        final all = await uiRepo.loadEntries();
        expect(all[0].usedCount, 1);
        expect(all[0].lastUsedAt, DateTime.utc(2026, 12, 8, 9));
      },
    );

    test('uses default clock when clock is omitted', () async {
      final file = File('${tempDir.path}/default_clock.json');
      final fileRepo = FileLogbookPoolRepository(storageFile: file);
      final fakeRepo = FakeLogbookPoolRepository();

      await fileRepo.addEntry(
        activityLog: 'A',
        lessonLearned: 'L',
        obstacles: 'O',
      );
      await fakeRepo.addEntry(
        activityLog: 'A',
        lessonLearned: 'L',
        obstacles: 'O',
      );

      final fileResult = await fileRepo.markCurrentUsed();
      final fakeResult = await fakeRepo.markCurrentUsed();
      expect(fileResult.usedEntry?.lastUsedAt, isNotNull);
      expect(fakeResult.usedEntry?.lastUsedAt, isNotNull);
    });
  });
}

void runRepositoryContractTests({
  required String name,
  required LogbookPoolRepository Function(FakeClock clock) createRepo,
}) {
  group('$name contract', () {
    late FakeClock clock;
    late LogbookPoolRepository repo;

    setUp(() {
      clock = FakeClock(DateTime.utc(2026, 12, 8, 8));
      repo = createRepo(clock);
    });

    test(
      'empty pool returns empty list, null peek, and no-op markUsed',
      () async {
        expect(await repo.loadEntries(), isEmpty);
        expect(await repo.peekNext(), isNull);

        final result = await repo.markCurrentUsed();
        expect(result.usedEntry, isNull);
        expect(result.nextEntry, isNull);
        expect(result.wrapped, isFalse);
        expect(result.cursorIndex, 0);
      },
    );

    test('supports CRUD and reorderEntries while preserving cursor', () async {
      final e1 = await repo.addEntry(
        activityLog: 'A1',
        lessonLearned: 'L1',
        obstacles: 'O1',
      );
      final e2 = await repo.addEntry(
        activityLog: 'A2',
        lessonLearned: 'L2',
        obstacles: 'O2',
      );
      final e3 = await repo.addEntry(
        activityLog: 'A3',
        lessonLearned: 'L3',
        obstacles: 'O3',
      );

      expect((await repo.loadEntries()).map((e) => e.id), [
        e1.id,
        e2.id,
        e3.id,
      ]);

      final updated = await repo.updateEntry(
        e2.copyWith(activityLog: 'A2-edited'),
      );
      expect(updated?.activityLog, 'A2-edited');

      // Advance cursor to e2 (index 1).
      await repo.markCurrentUsed();
      expect((await repo.peekNext())?.id, e2.id);

      // Reorder to [e3, e1, e2]; cursor should follow e2 to index 2.
      final reordered = await repo.reorderEntries([e3.id, e1.id, e2.id]);
      expect(reordered.map((e) => e.id), [e3.id, e1.id, e2.id]);
      expect((await repo.peekNext())?.id, e2.id);

      // Partial orderedIds preserves omitted entries at the end.
      final partial = await repo.reorderEntries([e1.id]);
      expect(partial.map((e) => e.id), [e1.id, e3.id, e2.id]);
    });

    test(
      'peekNext is idempotent and markCurrentUsed rotates with wrap-around',
      () async {
        final e1 = await repo.addEntry(
          activityLog: 'A1',
          lessonLearned: 'L1',
          obstacles: 'O1',
        );
        final e2 = await repo.addEntry(
          activityLog: 'A2',
          lessonLearned: 'L2',
          obstacles: 'O2',
        );

        expect((await repo.peekNext())?.id, e1.id);
        expect((await repo.peekNext())?.id, e1.id);

        final r1 = await repo.markCurrentUsed();
        expect(r1.usedEntry?.id, e1.id);
        expect(r1.usedEntry?.usedCount, 1);
        expect(r1.nextEntry?.id, e2.id);
        expect(r1.wrapped, isFalse);
        expect(r1.cursorIndex, 1);

        clock.currentTime = DateTime.utc(2026, 12, 9, 8);
        final r2 = await repo.markCurrentUsed();
        expect(r2.usedEntry?.id, e2.id);
        expect(r2.usedEntry?.usedCount, 1);
        expect(r2.usedEntry?.lastUsedAt, DateTime.utc(2026, 12, 9, 8));
        expect(r2.nextEntry?.id, e1.id);
        expect(r2.wrapped, isTrue);
        expect(r2.cursorIndex, 0);
      },
    );

    test('deleting before, at, and after cursor keeps cursor valid', () async {
      final e1 = await repo.addEntry(
        activityLog: 'A1',
        lessonLearned: 'L1',
        obstacles: 'O1',
      );
      final e2 = await repo.addEntry(
        activityLog: 'A2',
        lessonLearned: 'L2',
        obstacles: 'O2',
      );
      final e3 = await repo.addEntry(
        activityLog: 'A3',
        lessonLearned: 'L3',
        obstacles: 'O3',
      );
      final e4 = await repo.addEntry(
        activityLog: 'A4',
        lessonLearned: 'L4',
        obstacles: 'O4',
      );

      // Move cursor to index 2 (e3).
      await repo.markCurrentUsed();
      await repo.markCurrentUsed();
      expect((await repo.peekNext())?.id, e3.id);

      // Delete after cursor (e4): cursor remains at e3.
      expect(await repo.deleteEntry(e4.id), isTrue);
      expect((await repo.peekNext())?.id, e3.id);

      // Delete before cursor (e1): cursor shifts left so it still points to e3.
      expect(await repo.deleteEntry(e1.id), isTrue);
      expect((await repo.peekNext())?.id, e3.id);

      // Delete at cursor when it is the last item (e3): wraps to index 0 (e2).
      expect(await repo.deleteEntry(e3.id), isTrue);
      expect((await repo.peekNext())?.id, e2.id);

      // Delete final item: pool is empty and peekNext is null.
      expect(await repo.deleteEntry(e2.id), isTrue);
      expect(await repo.peekNext(), isNull);
      expect(await repo.deleteEntry('missing'), isFalse);
    });

    test(
      'importFromJson supports append, replace, and atomic failure',
      () async {
        await repo.addEntry(
          activityLog: 'Existing',
          lessonLearned: 'L',
          obstacles: 'O',
        );

        const validJson = '''
[
  {
    "activity_log": "Imported 1",
    "lesson_learned": "Lesson 1",
    "obstacles": "None"
  }
]
''';

        final appendResult = await repo.importFromJson(validJson);
        expect(appendResult, isA<LogbookImportSuccess>());
        final appendSuccess = appendResult as LogbookImportSuccess;
        expect(appendSuccess.importedCount, 1);
        expect(appendSuccess.totalCount, 2);

        // Invalid import must not mutate existing entries.
        final invalidResult = await repo.importFromJson(
          '[{"activity_log": "", "lesson_learned": "L", "obstacles": "O"}]',
          mode: LogbookImportMode.replace,
        );
        expect(invalidResult, isA<LogbookImportFailure>());
        expect(await repo.loadEntries(), hasLength(2));

        // Replace mode replaces all entries and resets cursor.
        final replaceResult = await repo.importFromJson(
          validJson,
          mode: LogbookImportMode.replace,
        );
        expect(replaceResult, isA<LogbookImportSuccess>());
        final replaceSuccess = replaceResult as LogbookImportSuccess;
        expect(replaceSuccess.importedCount, 1);
        expect(replaceSuccess.totalCount, 1);
        expect((await repo.peekNext())?.activityLog, 'Imported 1');
      },
    );
  });
}
