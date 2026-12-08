import 'package:auto_attendance/attendance/bloc/attendance_bloc.dart';
import 'package:auto_attendance/attendance/data/attendance_repository.dart';
import 'package:auto_attendance/auth/bloc/auth_bloc.dart';
import 'package:auto_attendance/l10n/l10n.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class AttendancePage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AttendanceBloc>(
      create: (context) =>
          AttendanceBloc(repository: context.read<AttendanceRepository>())
            ..add(const AttendanceStatusRequested()),
      child: const AttendanceView(),
    );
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
      body: Center(
        child: BlocBuilder<AttendanceBloc, AttendanceState>(
          builder: (context, state) {
            final label = switch (state.viewStatus) {
              AttendanceViewStatus.initial ||
              AttendanceViewStatus.loading => l10n.attendanceIdleStatus,
              AttendanceViewStatus.loaded => l10n.attendanceReadyStatus,
              AttendanceViewStatus.failure => l10n.attendanceErrorStatus,
            };
            return Text(label, key: const Key('attendance_status_text'));
          },
        ),
      ),
    );
  }
}
