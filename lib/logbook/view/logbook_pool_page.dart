import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/l10n/l10n.dart';
import 'package:auto_attendance/logbook/bloc/logbook_pool_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class LogbookPoolPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<LogbookPoolBloc>(
      create: (context) => LogbookPoolBloc(
        repository: context.read<LogbookPoolRepository>(),
        filePicker: context.read<JsonFilePicker>(),
      )..add(const LogbookPoolLoadRequested()),
      child: const LogbookPoolView(),
    );
  }
}

class LogbookPoolView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.logbookPageTitle)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: BlocBuilder<LogbookPoolBloc, LogbookManagerState>(
                  builder: (context, state) {
                    if (state.status == LogbookPoolStatus.initial ||
                        state.status == LogbookPoolStatus.loading) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (state.status == LogbookPoolStatus.failure) {
                      return _ErrorState(
                        onRetry: () => context.read<LogbookPoolBloc>().add(
                          const LogbookPoolLoadRequested(),
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (state.importSuccessCount != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child: _InfoBanner(
                              icon: Icons.check_circle_outline,
                              message: l10n.logbookImportSuccessBanner(
                                state.importSuccessCount!,
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  key: const Key('logbook_add_entry_button'),
                                  onPressed: () => _showEntryDialog(context),
                                  icon: const Icon(Icons.add),
                                  label: Text(l10n.logbookAddEntryButton),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key('logbook_import_json_button'),
                                  onPressed: () => _showImportSheet(context),
                                  icon: const Icon(Icons.upload_file_outlined),
                                  label: Text(l10n.logbookImportJsonButton),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: state.entries.isEmpty
                              ? const _EmptyPoolView()
                              : ReorderableListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    32,
                                  ),
                                  buildDefaultDragHandles: false,
                                  itemCount: state.entries.length,
                                  onReorderItem: (oldIndex, newIndex) {
                                    context.read<LogbookPoolBloc>().add(
                                      LogbookPoolEntriesReordered(
                                        oldIndex: oldIndex,
                                        newIndex: newIndex,
                                      ),
                                    );
                                  },
                                  itemBuilder: (context, index) {
                                    final entry = state.entries[index];
                                    return _LogbookEntryCard(
                                      key: ValueKey(entry.id),
                                      index: index,
                                      entry: entry,
                                      isNextUp: entry.id == state.nextEntryId,
                                      onEdit: () => _showEntryDialog(
                                        context,
                                        existing: entry,
                                      ),
                                      onDelete: () =>
                                          context.read<LogbookPoolBloc>().add(
                                            LogbookPoolEntryDeleted(entry.id),
                                          ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showEntryDialog(
    BuildContext context, {
    LogbookEntry? existing,
  }) async {
    final bloc = context.read<LogbookPoolBloc>();
    await showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: _LogbookEntryDialog(existing: existing),
      ),
    );
  }

  Future<void> _showImportSheet(BuildContext context) async {
    final bloc = context.read<LogbookPoolBloc>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          BlocProvider.value(value: bloc, child: const _LogbookImportSheet()),
    );
  }
}

class _LogbookEntryCard extends StatelessWidget {
  const new({
    required this.index,
    required this.entry,
    required this.isNextUp,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final int index;
  final LogbookEntry entry;
  final bool isNextUp;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (isNextUp)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.play_arrow_outlined,
                                size: 16,
                                color: colorScheme.onPrimaryContainer,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l10n.logbookNextUpBadge,
                                style: textTheme.labelLarge?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Text(
                        l10n.logbookUsedCountLabel(entry.usedCount),
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: Key('logbook_edit_${entry.id}'),
                  tooltip: l10n.logbookEditTooltip,
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  key: Key('logbook_delete_${entry.id}'),
                  tooltip: l10n.logbookDeleteTooltip,
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.drag_handle_outlined),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(entry.activityLog, style: textTheme.bodyLarge),
            const SizedBox(height: 4),
            Text(
              '${l10n.logbookLessonLabel}: ${entry.lessonLearned}',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${l10n.logbookObstaclesLabel}: ${entry.obstacles}',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyPoolView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.menu_book_outlined,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.logbookEmptyTitle,
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.logbookEmptyBody,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const new({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.logbookLoadError),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(l10n.logbookRetryButton),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const new({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: colorScheme.onPrimaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogbookEntryDialog extends StatefulWidget {
  const new({this.existing});

  final LogbookEntry? existing;

  @override
  State<_LogbookEntryDialog> createState() => _LogbookEntryDialogState();
}

class _LogbookEntryDialogState extends State<_LogbookEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _activityController;
  late final TextEditingController _lessonController;
  late final TextEditingController _obstaclesController;

  @override
  void initState() {
    super.initState();
    _activityController = TextEditingController(
      text: widget.existing?.activityLog ?? '',
    );
    _lessonController = TextEditingController(
      text: widget.existing?.lessonLearned ?? '',
    );
    _obstaclesController = TextEditingController(
      text: widget.existing?.obstacles ?? '',
    );
  }

  @override
  void dispose() {
    _activityController.dispose();
    _lessonController.dispose();
    _obstaclesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(
        isEdit ? l10n.logbookEditDialogTitle : l10n.logbookAddDialogTitle,
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('logbook_activity_field'),
                controller: _activityController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: l10n.logbookActivityLabel,
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.logbookFieldRequiredError
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('logbook_lesson_field'),
                controller: _lessonController,
                maxLines: 2,
                decoration: InputDecoration(labelText: l10n.logbookLessonLabel),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.logbookFieldRequiredError
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('logbook_obstacles_field'),
                controller: _obstaclesController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: l10n.logbookObstaclesLabel,
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.logbookFieldRequiredError
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.logbookCancelButton),
        ),
        FilledButton(
          key: const Key('logbook_entry_save_button'),
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final bloc = context.read<LogbookPoolBloc>();
            final existing = widget.existing;
            if (existing == null) {
              bloc.add(
                LogbookPoolEntryAdded(
                  activityLog: _activityController.text,
                  lessonLearned: _lessonController.text,
                  obstacles: _obstaclesController.text,
                ),
              );
            } else {
              bloc.add(
                LogbookPoolEntryUpdated(
                  existing.copyWith(
                    activityLog: _activityController.text.trim(),
                    lessonLearned: _lessonController.text.trim(),
                    obstacles: _obstaclesController.text.trim(),
                  ),
                ),
              );
            }
            Navigator.of(context).pop();
          },
          child: Text(l10n.logbookSaveButton),
        ),
      ],
    );
  }
}

class _LogbookImportSheet extends StatefulWidget {
  const new();

  @override
  State<_LogbookImportSheet> createState() => _LogbookImportSheetState();
}

class _LogbookImportSheetState extends State<_LogbookImportSheet> {
  final _jsonController = TextEditingController();

  @override
  void dispose() {
    _jsonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return BlocConsumer<LogbookPoolBloc, LogbookManagerState>(
      listenWhen: (prev, next) =>
          prev.importPreview?.rawJson != next.importPreview?.rawJson,
      listener: (context, state) {
        final raw = state.importPreview?.rawJson ?? '';
        if (raw != _jsonController.text) {
          _jsonController.text = raw;
        }
      },
      builder: (context, state) {
        final preview = state.importPreview;
        final mode = preview?.mode ?? LogbookImportMode.append;

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.logbookImportTitle, style: textTheme.titleMedium),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('logbook_import_pick_file_button'),
                    onPressed: () => context.read<LogbookPoolBloc>().add(
                      const LogbookPoolImportFilePicked(),
                    ),
                    icon: const Icon(Icons.folder_open_outlined),
                    label: Text(l10n.logbookImportPickFileButton),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('logbook_import_json_field'),
                    controller: _jsonController,
                    maxLines: 5,
                    decoration: InputDecoration(
                      labelText: l10n.logbookImportPasteLabel,
                    ),
                    onChanged: (value) => context.read<LogbookPoolBloc>().add(
                      LogbookPoolImportJsonChanged(rawJson: value),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<LogbookImportMode>(
                    segments: [
                      ButtonSegment(
                        value: LogbookImportMode.append,
                        label: Text(l10n.logbookImportModeAppend),
                      ),
                      ButtonSegment(
                        value: LogbookImportMode.replace,
                        label: Text(l10n.logbookImportModeReplace),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (selection) {
                      context.read<LogbookPoolBloc>().add(
                        LogbookPoolImportModeChanged(selection.first),
                      );
                    },
                  ),
                  if (preview != null && preview.errors.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final err in preview.errors.take(3))
                            Text(
                              err.index != null
                                  ? '#${err.index! + 1}: ${err.message}'
                                  : err.message,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ] else if (preview != null && preview.parsedCount > 0) ...[
                    const SizedBox(height: 12),
                    _InfoBanner(
                      icon: Icons.check_circle_outline,
                      message: l10n.logbookImportPreviewReady(
                        preview.parsedCount,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('logbook_import_confirm_button'),
                    onPressed: (preview != null && preview.canImport)
                        ? () {
                            context.read<LogbookPoolBloc>().add(
                              const LogbookPoolImportConfirmed(),
                            );
                            Navigator.of(context).pop();
                          }
                        : null,
                    child: Text(l10n.logbookImportConfirmButton),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
