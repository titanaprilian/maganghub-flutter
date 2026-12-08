import 'package:auto_attendance/attendance/bloc/attendance_bloc.dart';
import 'package:auto_attendance/attendance/data/attendance_api_client.dart';
import 'package:auto_attendance/attendance/data/attendance_repository.dart';
import 'package:auto_attendance/attendance/data/clock.dart';
import 'package:auto_attendance/attendance/data/daily_check_state.dart';
import 'package:auto_attendance/attendance/data/logbook_pool_repository.dart';
import 'package:auto_attendance/attendance/data/schedule_config_store.dart';
import 'package:auto_attendance/attendance/service/attendance_service.dart';
import 'package:auto_attendance/auth/bloc/auth_bloc.dart';
import 'package:auto_attendance/l10n/l10n.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class AttendancePage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AttendanceBloc>(
      create: (context) => AttendanceBloc(
        repository: context.read<AttendanceRepository>(),
        logbookPoolRepository: _maybeRead<LogbookPoolRepository>(context),
        scheduleConfigStore: _maybeRead<ScheduleConfigStore>(context),
        dailyCheckStateStore: _maybeRead<DailyCheckStateStore>(context),
        clock: _maybeRead<Clock>(context),
      )..add(const AttendanceStatusRequested()),
      child: const AttendanceView(),
    );
  }

  static T? _maybeRead<T>(BuildContext context) {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }
}

class AttendanceView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final authBloc = context.select<AuthBloc?, AuthBloc?>((bloc) => bloc);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.attendanceAppBarTitle),
        actions: [
          if (authBloc != null)
            IconButton(
              key: const Key('attendance_logout_button'),
              tooltip: l10n.logoutTooltip,
              icon: const Icon(Icons.logout_outlined),
              onPressed: () => authBloc.add(const AuthLogoutRequested()),
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: BlocBuilder<AttendanceBloc, AttendanceState>(
                  builder: (context, state) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _TodayStatusCard(state: state),
                          const SizedBox(height: 16),
                          _ScheduleSummaryCard(state: state),
                          const SizedBox(height: 16),
                          _NextLogbookCard(state: state),
                          const SizedBox(height: 16),
                          _RunHistoryCard(state: state),
                        ],
                      ),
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
}

class _TodayStatusCard extends StatelessWidget {
  const new({required this.state});

  final AttendanceState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final statusLabel = switch (state.viewStatus) {
      AttendanceViewStatus.initial ||
      AttendanceViewStatus.loading => l10n.attendanceIdleStatus,
      AttendanceViewStatus.loaded => l10n.attendanceReadyStatus,
      AttendanceViewStatus.failure => l10n.attendanceErrorStatus,
    };

    final isLoading = state.viewStatus == AttendanceViewStatus.loading;
    final isCheckedIn = state.record.status == AttendanceStatus.checkedIn;
    final checkedInAt = state.record.checkedInAt;
    final detailText = switch (state.viewStatus) {
      AttendanceViewStatus.initial ||
      AttendanceViewStatus.loading => l10n.dashboardCheckingStatus,
      AttendanceViewStatus.failure => l10n.dashboardCheckFailed,
      AttendanceViewStatus.loaded when isCheckedIn && checkedInAt != null =>
        l10n.dashboardCheckedInAt(_formatWibTime(checkedInAt)),
      AttendanceViewStatus.loaded => l10n.dashboardNotCheckedIn,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(l10n.dashboardTodayTitle, style: textTheme.titleMedium),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: state.viewStatus == AttendanceViewStatus.failure
                        ? colorScheme.errorContainer
                        : colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        state.viewStatus == AttendanceViewStatus.failure
                            ? Icons.error_outline
                            : (isCheckedIn
                                  ? Icons.check_circle_outline
                                  : Icons.schedule),
                        size: 16,
                        color: state.viewStatus == AttendanceViewStatus.failure
                            ? colorScheme.onErrorContainer
                            : colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        key: const Key('attendance_status_text'),
                        style: textTheme.labelLarge?.copyWith(
                          color:
                              state.viewStatus == AttendanceViewStatus.failure
                              ? colorScheme.onErrorContainer
                              : colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(detailText, style: textTheme.bodyLarge),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('dashboard_check_now_button'),
              onPressed: isLoading
                  ? null
                  : () => context.read<AttendanceBloc>().add(
                      const AttendanceStatusRequested(),
                    ),
              child: Text(l10n.dashboardCheckNowButton),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleSummaryCard extends StatelessWidget {
  const new({required this.state});

  final AttendanceState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final config = state.scheduleConfig;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                config.enabled
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_paused_outlined,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.dashboardNextScheduleTitle,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    config.enabled
                        ? l10n.dashboardNextScheduleSummary(
                            config.reminderStartTime.format(),
                            config.autoAbsentDeadline.format(),
                          )
                        : l10n.dashboardAutomationPaused,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextLogbookCard extends StatelessWidget {
  const new({required this.state});

  final AttendanceState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final entry = state.nextLogbookEntry;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.dashboardNextLogbookTitle, style: textTheme.titleMedium),
            const SizedBox(height: 8),
            if (entry == null)
              Text(
                l10n.dashboardNoLogbookEntry,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              Text(entry.activityLog, style: textTheme.bodyLarge),
              const SizedBox(height: 4),
              Text(
                '${l10n.logbookLessonLabel}: ${entry.lessonLearned}',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RunHistoryCard extends StatelessWidget {
  const new({required this.state});

  final AttendanceState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final history = state.recentHistory.reversed.toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.dashboardRunHistoryTitle, style: textTheme.titleMedium),
            const SizedBox(height: 8),
            if (history.isEmpty)
              Text(
                l10n.dashboardNoRunHistory,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (final item in history) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(_outcomeIcon(item.outcome), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_outcomeLabel(l10n, item.outcome)} · '
                              '${_formatWibTime(item.timestamp)} WIB',
                              style: textTheme.labelLarge?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            if (item.message.isNotEmpty)
                              Text(
                                item.message,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }

  static IconData _outcomeIcon(CheckRunOutcome outcome) => switch (outcome) {
    CheckRunOutcome.skipped => Icons.skip_next_outlined,
    CheckRunOutcome.reminded => Icons.notifications_outlined,
    CheckRunOutcome.submitted => Icons.check_circle_outline,
    CheckRunOutcome.dryRun => Icons.science_outlined,
    CheckRunOutcome.error => Icons.error_outline,
  };

  static String _outcomeLabel(AppLocalizations l10n, CheckRunOutcome outcome) =>
      switch (outcome) {
        CheckRunOutcome.skipped => l10n.dashboardOutcomeSkipped,
        CheckRunOutcome.reminded => l10n.dashboardOutcomeReminded,
        CheckRunOutcome.submitted => l10n.dashboardOutcomeSubmitted,
        CheckRunOutcome.dryRun => l10n.dashboardOutcomeDryRun,
        CheckRunOutcome.error => l10n.dashboardOutcomeError,
      };
}

String _formatWibTime(DateTime instant) {
  final wib = AttendanceService.toWib(instant);
  final hh = wib.hour.toString().padLeft(2, '0');
  final mm = wib.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}
