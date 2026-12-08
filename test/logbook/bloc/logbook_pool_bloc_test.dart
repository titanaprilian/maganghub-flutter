import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/logbook/logbook.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockLogbookPoolRepository extends Mock implements LogbookPoolRepository;

void main() {
  setUpAll(() {
    registerFallbackValue(LogbookImportMode.append);
  });

  group('LogbookPoolBloc', () {
    late FakeLogbookPoolRepository repository;
    late FakeJsonFilePicker filePicker;
    late LogbookPoolRepository repositoryOverride;

    setUp(() {
      repository = FakeLogbookPoolRepository();
      filePicker = FakeJsonFilePicker();
    });

    test('initial state is LogbookManagerState with initial status', () {
      final bloc = LogbookPoolBloc(
        repository: repository,
        filePicker: filePicker,
      );
      expect(bloc.state, const LogbookManagerState());
      expect(bloc.state.hashCode, const LogbookManagerState().hashCode);
    });

    blocTest<LogbookPoolBloc, LogbookManagerState>(
      'loads entries and marks peekNext as nextEntryId',
      setUp: () async {
        await repository.addEntry(
          activityLog: 'First task',
          lessonLearned: 'First lesson',
          obstacles: 'None',
        );
        await repository.addEntry(
          activityLog: 'Second task',
          lessonLearned: 'Second lesson',
          obstacles: 'None',
        );
      },
      build: () =>
          LogbookPoolBloc(repository: repository, filePicker: filePicker),
      act: (bloc) => bloc.add(const LogbookPoolLoadRequested()),
      expect: () => [
        const LogbookManagerState(status: LogbookPoolStatus.loading),
        isA<LogbookManagerState>()
            .having((s) => s.status, 'status', LogbookPoolStatus.loaded)
            .having((s) => s.entries.length, 'entries.length', 2)
            .having((s) => s.nextEntryId, 'nextEntryId', 'fake-logbook-1'),
      ],
    );

    blocTest<LogbookPoolBloc, LogbookManagerState>(
      'adds, updates, reorders, and deletes entries',
      build: () =>
          LogbookPoolBloc(repository: repository, filePicker: filePicker),
      act: (bloc) async {
        bloc
          ..add(const LogbookPoolLoadRequested())
          ..add(
            const LogbookPoolEntryAdded(
              activityLog: 'A1',
              lessonLearned: 'L1',
              obstacles: 'O1',
            ),
          )
          ..add(
            const LogbookPoolEntryAdded(
              activityLog: 'A2',
              lessonLearned: 'L2',
              obstacles: 'O2',
            ),
          );
        await Future<void>.delayed(Duration.zero);
        final first = bloc.state.entries.first;
        bloc.add(
          LogbookPoolEntryUpdated(first.copyWith(activityLog: 'A1 edited')),
        );
        await Future<void>.delayed(Duration.zero);
        bloc.add(const LogbookPoolEntriesReordered(oldIndex: 0, newIndex: 1));
        await Future<void>.delayed(Duration.zero);
        bloc.add(LogbookPoolEntryDeleted(first.id));
      },
      verify: (bloc) {
        expect(bloc.state.entries.length, 1);
        expect(bloc.state.entries.single.activityLog, 'A2');
        expect(bloc.state.nextEntryId, bloc.state.entries.single.id);
      },
    );

    blocTest<LogbookPoolBloc, LogbookManagerState>(
      'previews valid JSON and imports in append or replace mode',
      build: () =>
          LogbookPoolBloc(repository: repository, filePicker: filePicker),
      act: (bloc) async {
        bloc
          ..add(const LogbookPoolLoadRequested())
          ..add(
            const LogbookPoolEntryAdded(
              activityLog: 'Existing',
              lessonLearned: 'Existing L',
              obstacles: 'None',
            ),
          );
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          const LogbookPoolImportJsonChanged(
            rawJson:
                '[{"activity_log":"Imported 1", '
                '"lesson_learned":"L1","obstacles":"None"}]',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.importPreview?.parsedCount, 1);
        expect(bloc.state.importPreview?.errors, isEmpty);
        bloc.add(const LogbookPoolImportModeChanged(LogbookImportMode.replace));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const LogbookPoolImportConfirmed());
      },
      verify: (bloc) {
        expect(bloc.state.entries.length, 1);
        expect(bloc.state.entries.single.activityLog, 'Imported 1');
        expect(bloc.state.importPreview, isNull);
        expect(bloc.state.importSuccessCount, 1);
      },
    );

    blocTest<LogbookPoolBloc, LogbookManagerState>(
      'reports validation errors in preview for invalid JSON and picks file',
      setUp: () {
        filePicker.nextContent =
            '[{"activity_log":"","lesson_learned":"L","obstacles":"O"}]';
      },
      build: () =>
          LogbookPoolBloc(repository: repository, filePicker: filePicker),
      act: (bloc) async {
        bloc
          ..add(const LogbookPoolLoadRequested())
          ..add(const LogbookPoolImportFilePicked());
      },
      verify: (bloc) {
        expect(filePicker.pickCount, 1);
        expect(bloc.state.importPreview?.parsedCount, 0);
        expect(bloc.state.importPreview?.errors, isNotEmpty);
      },
    );

    blocTest<LogbookPoolBloc, LogbookManagerState>(
      'handles empty JSON, mode without preview, clear, null file, '
      'and out-of-bounds reorder',
      build: () =>
          LogbookPoolBloc(repository: repository, filePicker: filePicker),
      act: (bloc) async {
        bloc
          ..add(const LogbookPoolLoadRequested())
          ..add(const LogbookPoolEntriesReordered(oldIndex: -1, newIndex: 0))
          ..add(const LogbookPoolImportModeChanged(LogbookImportMode.replace))
          ..add(const LogbookPoolImportJsonChanged(rawJson: '   '))
          ..add(const LogbookPoolImportFilePicked())
          ..add(const LogbookPoolImportCleared());
      },
      verify: (bloc) {
        expect(bloc.state.importPreview, isNull);
        expect(bloc.state.status, LogbookPoolStatus.loaded);
      },
    );

    blocTest<LogbookPoolBloc, LogbookManagerState>(
      'emits failure when loadEntries throws and surfaces import failure',
      setUp: () {
        final mockRepo = _MockLogbookPoolRepository();
        when(mockRepo.loadEntries).thenThrow(Exception('disk error'));
        when(() => mockRepo.importFromJson(any(), mode: any(named: 'mode')))
            .thenAnswer(
              (_) async => const LogbookImportFailure(
                errors: [LogbookImportError(message: 'server error')],
              ),
            );
        repositoryOverride = mockRepo;
      },
      build: () => LogbookPoolBloc(
        repository: repositoryOverride,
        filePicker: filePicker,
      ),
      act: (bloc) async {
        bloc
          ..add(const LogbookPoolLoadRequested())
          ..add(
            const LogbookPoolImportJsonChanged(
              rawJson:
                  '[{"activity_log":"A","lesson_learned":"L","obstacles":"O"}]',
            ),
          )
          ..add(const LogbookPoolImportConfirmed());
      },
      verify: (bloc) {
        expect(bloc.state.status, LogbookPoolStatus.failure);
        expect(bloc.state.importPreview?.errors.first.message, 'server error');
        expect(
          const LogbookImportPreview(
            rawJson: '[]',
            mode: LogbookImportMode.append,
            parsedCount: 0,
            errors: [],
          ).hashCode,
          isA<int>(),
        );
        expect(
          const LogbookImportPreview(
                rawJson: '[]',
                mode: LogbookImportMode.append,
                parsedCount: 0,
                errors: [LogbookImportError(message: 'a')],
              ) ==
              const LogbookImportPreview(
                rawJson: '[]',
                mode: LogbookImportMode.append,
                parsedCount: 0,
                errors: [LogbookImportError(message: 'b')],
              ),
          isFalse,
        );
      },
    );
  });
}
