import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/bloc/auth_bloc.dart';
import 'package:auto_attendance/l10n/l10n.dart';
import 'package:auto_attendance/settings/bloc/settings_bloc.dart';
import 'package:auto_attendance/settings/data/settings_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SettingsBloc>(
      create: (context) =>
          SettingsBloc(repository: context.read<SettingsRepository>())
            ..add(const SettingsLoadRequested()),
      child: const SettingsView(),
    );
  }
}

class SettingsView extends StatefulWidget {
  const new({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final _locationFormKey = GlobalKey<FormState>();
  final _labelController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();
  bool _syncedControllers = false;

  static const _weekdayShortNames = <int, String>{
    DateTime.monday: 'Mon',
    DateTime.tuesday: 'Tue',
    DateTime.wednesday: 'Wed',
    DateTime.thursday: 'Thu',
    DateTime.friday: 'Fri',
    DateTime.saturday: 'Sat',
    DateTime.sunday: 'Sun',
  };

  @override
  void dispose() {
    _labelController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  void _syncLocationControllers(SettingsState state) {
    _labelController.text = state.locationLabel;
    _latController.text = state.latitude?.toString() ?? '';
    _lngController.text = state.longitude?.toString() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final authBloc = context.select<AuthBloc?, AuthBloc?>((bloc) => bloc);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsPageTitle)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: BlocConsumer<SettingsBloc, SettingsState>(
                  listener: (context, state) {
                    if (state.status == SettingsStatus.loaded &&
                        (!_syncedControllers ||
                            state.feedback == SettingsFeedback.locationReset)) {
                      _syncedControllers = true;
                      _syncLocationControllers(state);
                    }
                  },
                  builder: (context, state) {
                    if (state.status == SettingsStatus.initial ||
                        state.status == SettingsStatus.loading) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!state.config.batteryHelperDismissed) ...[
                            const _BatteryOptimizationCard(),
                            const SizedBox(height: 16),
                          ],
                          _MasterToggleCard(config: state.config),
                          const SizedBox(height: 16),
                          _ScheduleCard(
                            config: state.config,
                            validationError: state.validationError,
                            weekdayShortNames: _weekdayShortNames,
                          ),
                          const SizedBox(height: 16),
                          _LocationCard(
                            formKey: _locationFormKey,
                            labelController: _labelController,
                            latController: _latController,
                            lngController: _lngController,
                          ),
                          if (authBloc != null) ...[
                            const SizedBox(height: 16),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      l10n.settingsAccountSectionTitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      key: const Key('settings_logout_button'),
                                      onPressed: () => authBloc.add(
                                        const AuthLogoutRequested(),
                                      ),
                                      icon: const Icon(Icons.logout_outlined),
                                      label: Text(l10n.settingsLogoutButton),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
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

class _BatteryOptimizationCard extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: colorScheme.primaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.battery_saver_outlined,
                  color: colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.settingsBatteryCardTitle,
                    style: textTheme.titleMedium?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.settingsBatteryCardBody,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: const Key('settings_battery_open_button'),
                    onPressed: () => context.read<SettingsBloc>().add(
                      const SettingsBatteryOptimizationOpened(),
                    ),
                    child: Text(l10n.settingsBatteryOpenButton),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  key: const Key('settings_battery_dismiss_button'),
                  onPressed: () => context.read<SettingsBloc>().add(
                    const SettingsBatteryHelperDismissed(),
                  ),
                  child: Text(l10n.settingsBatteryDismissButton),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MasterToggleCard extends StatelessWidget {
  const new({required this.config});

  final ScheduleConfig config;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      child: SwitchListTile(
        key: const Key('settings_master_toggle'),
        value: config.enabled,
        onChanged: (value) =>
            context.read<SettingsBloc>().add(SettingsEnabledToggled(value)),
        title: Text(l10n.settingsAutoAbsentTitle),
        subtitle: Text(l10n.settingsAutoAbsentSubtitle),
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const new({
    required this.config,
    required this.validationError,
    required this.weekdayShortNames,
  });

  final ScheduleConfig config;
  final SettingsValidationError? validationError;
  final Map<int, String> weekdayShortNames;

  Future<void> _pickTime(
    BuildContext context, {
    required ClockTime initial,
    required ValueChanged<ClockTime> onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      onPicked(ClockTime(hour: picked.hour, minute: picked.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tabularStyle = textTheme.bodyLarge?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.settingsScheduleSectionTitle,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ListTile(
              key: const Key('settings_reminder_time_tile'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.notifications_active_outlined),
              title: Text(l10n.settingsReminderStartLabel),
              trailing: Text(
                '${config.reminderStartTime.format()} WIB',
                style: tabularStyle,
              ),
              onTap: () => _pickTime(
                context,
                initial: config.reminderStartTime,
                onPicked: (time) => context.read<SettingsBloc>().add(
                  SettingsReminderTimeChanged(time),
                ),
              ),
            ),
            ListTile(
              key: const Key('settings_deadline_time_tile'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_outlined),
              title: Text(l10n.settingsDeadlineLabel),
              trailing: Text(
                '${config.autoAbsentDeadline.format()} WIB',
                style: tabularStyle,
              ),
              onTap: () => _pickTime(
                context,
                initial: config.autoAbsentDeadline,
                onPicked: (time) => context.read<SettingsBloc>().add(
                  SettingsDeadlineTimeChanged(time),
                ),
              ),
            ),
            if (validationError ==
                SettingsValidationError.reminderAfterDeadline) ...[
              const SizedBox(height: 8),
              Container(
                key: const Key('settings_time_validation_error'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.settingsInvalidTimeWindowError,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 24),
            Text(
              l10n.settingsOffDaysSectionTitle,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final entry in weekdayShortNames.entries)
                  FilterChip(
                    key: Key('settings_offday_${entry.key}'),
                    label: Text(entry.value),
                    selected: config.offDays.contains(entry.key),
                    onSelected: (_) => context.read<SettingsBloc>().add(
                      SettingsOffDayToggled(entry.key),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const Key('settings_holidays_toggle'),
              contentPadding: EdgeInsets.zero,
              value: config.checkNationalHolidays,
              onChanged: (value) => context.read<SettingsBloc>().add(
                SettingsNationalHolidaysToggled(value),
              ),
              title: Text(l10n.settingsNationalHolidaysLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const new({
    required this.formKey,
    required this.labelController,
    required this.latController,
    required this.lngController,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController labelController;
  final TextEditingController latController;
  final TextEditingController lngController;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.settingsLocationSectionTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('settings_location_label_field'),
                controller: labelController,
                decoration: InputDecoration(
                  labelText: l10n.settingsLocationLabel,
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.logbookFieldRequiredError
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('settings_latitude_field'),
                      controller: latController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.settingsLatitudeLabel,
                      ),
                      validator: (v) => double.tryParse(v?.trim() ?? '') == null
                          ? l10n.settingsInvalidCoordinatesError
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const Key('settings_longitude_field'),
                      controller: lngController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.settingsLongitudeLabel,
                      ),
                      validator: (v) => double.tryParse(v?.trim() ?? '') == null
                          ? l10n.settingsInvalidCoordinatesError
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('settings_save_location_button'),
                onPressed: () {
                  if (!(formKey.currentState?.validate() ?? false)) return;
                  context.read<SettingsBloc>().add(
                    SettingsLocationSaved(
                      label: labelController.text,
                      latitude: double.parse(latController.text.trim()),
                      longitude: double.parse(lngController.text.trim()),
                    ),
                  );
                },
                child: Text(l10n.settingsSaveLocationButton),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('settings_reset_location_button'),
                onPressed: () => context.read<SettingsBloc>().add(
                  const SettingsLocationResetRequested(),
                ),
                child: Text(l10n.settingsResetLocationButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
