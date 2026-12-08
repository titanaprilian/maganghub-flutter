import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/l10n/l10n.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class App extends StatelessWidget {
  const new({required this.attendanceRepository, super.key});

  final AttendanceRepository attendanceRepository;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<AttendanceRepository>.value(
      value: attendanceRepository,
      child: MaterialApp(
        theme: ThemeData(
          appBarTheme: AppBarTheme(
            backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          ),
          useMaterial3: true,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AttendancePage(),
      ),
    );
  }
}
