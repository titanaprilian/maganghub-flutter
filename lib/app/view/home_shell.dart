import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/l10n/l10n.dart';
import 'package:auto_attendance/logbook/logbook.dart';
import 'package:auto_attendance/settings/settings.dart';
import 'package:material_ui/material_ui.dart';

class HomeShell extends StatefulWidget {
  const new({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: switch (_selectedIndex) {
        0 => const AttendancePage(),
        1 => const LogbookPoolPage(),
        _ => const SettingsPage(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        indicatorColor: colorScheme.primaryContainer,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          NavigationDestination(
            key: const Key('nav_dashboard_tab'),
            icon: const Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today, color: colorScheme.primary),
            label: l10n.navDashboardLabel,
          ),
          NavigationDestination(
            key: const Key('nav_logbook_tab'),
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book, color: colorScheme.primary),
            label: l10n.navLogbookLabel,
          ),
          NavigationDestination(
            key: const Key('nav_settings_tab'),
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings, color: colorScheme.primary),
            label: l10n.navSettingsLabel,
          ),
        ],
      ),
    );
  }
}
