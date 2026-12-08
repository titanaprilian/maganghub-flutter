import 'package:auto_attendance/attendance/attendance.dart';
import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';

part 'logbook_pool_event.dart';
part 'logbook_pool_state.dart';

class LogbookPoolBloc extends Bloc<LogbookPoolEvent, LogbookManagerState> {
  new({required this._repository, JsonFilePicker? filePicker})
    : _filePicker = filePicker ?? const MethodChannelJsonFilePicker(),
      super(const LogbookManagerState()) {
    on<LogbookPoolLoadRequested>(_onLoadRequested);
    on<LogbookPoolEntryAdded>(_onEntryAdded);
    on<LogbookPoolEntryUpdated>(_onEntryUpdated);
    on<LogbookPoolEntryDeleted>(_onEntryDeleted);
    on<LogbookPoolEntriesReordered>(_onEntriesReordered);
    on<LogbookPoolImportJsonChanged>(_onImportJsonChanged);
    on<LogbookPoolImportModeChanged>(_onImportModeChanged);
    on<LogbookPoolImportFilePicked>(_onImportFilePicked);
    on<LogbookPoolImportConfirmed>(_onImportConfirmed);
    on<LogbookPoolImportCleared>(_onImportCleared);
  }

  final LogbookPoolRepository _repository;
  final JsonFilePicker _filePicker;

  Future<void> _onLoadRequested(
    LogbookPoolLoadRequested event,
    Emitter<LogbookManagerState> emit,
  ) async {
    emit(state.copyWith(status: LogbookPoolStatus.loading));
    await _reloadAndEmit(emit);
  }

  Future<void> _onEntryAdded(
    LogbookPoolEntryAdded event,
    Emitter<LogbookManagerState> emit,
  ) async {
    await _repository.addEntry(
      activityLog: event.activityLog.trim(),
      lessonLearned: event.lessonLearned.trim(),
      obstacles: event.obstacles.trim(),
    );
    await _reloadAndEmit(emit, clearSuccessCount: true);
  }

  Future<void> _onEntryUpdated(
    LogbookPoolEntryUpdated event,
    Emitter<LogbookManagerState> emit,
  ) async {
    await _repository.updateEntry(event.entry);
    await _reloadAndEmit(emit, clearSuccessCount: true);
  }

  Future<void> _onEntryDeleted(
    LogbookPoolEntryDeleted event,
    Emitter<LogbookManagerState> emit,
  ) async {
    await _repository.deleteEntry(event.id);
    await _reloadAndEmit(emit, clearSuccessCount: true);
  }

  Future<void> _onEntriesReordered(
    LogbookPoolEntriesReordered event,
    Emitter<LogbookManagerState> emit,
  ) async {
    final current = [...state.entries];
    if (current.isEmpty) return;
    final newIndex = event.newIndex;
    if (event.oldIndex < 0 ||
        event.oldIndex >= current.length ||
        newIndex < 0 ||
        newIndex >= current.length) {
      return;
    }
    final moved = current.removeAt(event.oldIndex);
    current.insert(newIndex, moved);
    await _repository.reorderEntries([for (final e in current) e.id]);
    await _reloadAndEmit(emit, clearSuccessCount: true);
  }

  void _onImportJsonChanged(
    LogbookPoolImportJsonChanged event,
    Emitter<LogbookManagerState> emit,
  ) {
    final mode =
        event.mode ?? state.importPreview?.mode ?? LogbookImportMode.append;
    emit(
      state.copyWith(
        importPreview: _buildPreview(event.rawJson, mode),
        clearImportSuccessCount: true,
      ),
    );
  }

  void _onImportModeChanged(
    LogbookPoolImportModeChanged event,
    Emitter<LogbookManagerState> emit,
  ) {
    final current = state.importPreview;
    if (current == null) {
      emit(
        state.copyWith(
          importPreview: LogbookImportPreview(
            rawJson: '',
            mode: event.mode,
            parsedCount: 0,
            errors: const [],
          ),
        ),
      );
      return;
    }
    emit(state.copyWith(importPreview: current.copyWith(mode: event.mode)));
  }

  Future<void> _onImportFilePicked(
    LogbookPoolImportFilePicked event,
    Emitter<LogbookManagerState> emit,
  ) async {
    final content = await _filePicker.pickJsonContent();
    if (content == null) return;
    final mode = state.importPreview?.mode ?? LogbookImportMode.append;
    emit(
      state.copyWith(
        importPreview: _buildPreview(content, mode),
        clearImportSuccessCount: true,
      ),
    );
  }

  Future<void> _onImportConfirmed(
    LogbookPoolImportConfirmed event,
    Emitter<LogbookManagerState> emit,
  ) async {
    final preview = state.importPreview;
    if (preview == null || !preview.canImport) return;
    final result = await _repository.importFromJson(
      preview.rawJson,
      mode: preview.mode,
    );
    switch (result) {
      case LogbookImportSuccess(:final importedCount):
        await _reloadAndEmit(
          emit,
          clearPreview: true,
          importSuccessCount: importedCount,
        );
      case LogbookImportFailure(:final errors):
        emit(
          state.copyWith(
            importPreview: preview.copyWith(parsedCount: 0, errors: errors),
          ),
        );
    }
  }

  void _onImportCleared(
    LogbookPoolImportCleared event,
    Emitter<LogbookManagerState> emit,
  ) {
    emit(
      state.copyWith(clearImportPreview: true, clearImportSuccessCount: true),
    );
  }

  LogbookImportPreview _buildPreview(String rawJson, LogbookImportMode mode) {
    if (rawJson.trim().isEmpty) {
      return LogbookImportPreview(
        rawJson: rawJson,
        mode: mode,
        parsedCount: 0,
        errors: const [],
      );
    }
    var seq = 0;
    final parsed = LogbookPoolParser.parse(
      rawJson,
      generateId: () => 'preview-${++seq}',
    );
    return switch (parsed) {
      LogbookParsedEntries(:final entries) => LogbookImportPreview(
        rawJson: rawJson,
        mode: mode,
        parsedCount: entries.length,
        errors: const [],
      ),
      LogbookParseErrors(:final errors) => LogbookImportPreview(
        rawJson: rawJson,
        mode: mode,
        parsedCount: 0,
        errors: errors,
      ),
    };
  }

  Future<void> _reloadAndEmit(
    Emitter<LogbookManagerState> emit, {
    bool clearPreview = false,
    bool clearSuccessCount = false,
    int? importSuccessCount,
  }) async {
    try {
      final entries = await _repository.loadEntries();
      final next = await _repository.peekNext();
      emit(
        state.copyWith(
          status: LogbookPoolStatus.loaded,
          entries: List<LogbookEntry>.unmodifiable(entries),
          nextEntryId: next?.id,
          clearNextEntryId: next == null,
          clearImportPreview: clearPreview,
          clearImportSuccessCount: clearSuccessCount,
          importSuccessCount: importSuccessCount,
        ),
      );
    } on Exception {
      emit(state.copyWith(status: LogbookPoolStatus.failure));
    }
  }
}
