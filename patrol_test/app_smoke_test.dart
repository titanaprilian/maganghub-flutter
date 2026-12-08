import 'package:auto_attendance/app/app.dart';
import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patrol/patrol.dart';

void main() {
  patrolTest('launches development app, signs in, manages logbook pool, '
      'and updates settings', ($) async {
    final repository = AttendanceRepository(
      apiClient: FakeAttendanceApiClient(),
      clock: FakeClock(),
    );
    final authRepository = FakeAuthRepository();
    final logbookPoolRepository = FakeLogbookPoolRepository();
    final scheduleConfigStore = FakeScheduleConfigStore();

    await $.pumpWidgetAndSettle(
      App(
        attendanceRepository: repository,
        authRepository: authRepository,
        logbookPoolRepository: logbookPoolRepository,
        scheduleConfigStore: scheduleConfigStore,
      ),
    );

    // 1. First-launch fake login.
    expect($('Sign in to SIAPkerja'), findsOneWidget);
    await $(const Key('login_username_field')).enterText('intern@example.com');
    await $(const Key('login_password_field')).enterText('dev-password');
    await $(const Key('login_submit_button')).tap();
    await $.pumpAndSettle();

    expect($('Auto Attendance'), findsOneWidget);
    expect($('Ready'), findsOneWidget);

    // 2. Logbook pool: add entry and import logs_pool.json.
    await $(const Key('nav_logbook_tab')).tap();
    await $.pumpAndSettle();

    expect($('No logbook entries yet'), findsOneWidget);
    await $(const Key('logbook_add_entry_button')).tap();
    await $.pumpAndSettle();

    await $(const Key('logbook_activity_field')).enterText('Patrol task 1');
    await $(const Key('logbook_lesson_field')).enterText('Patrol lesson 1');
    await $(const Key('logbook_obstacles_field')).enterText('None');
    await $(const Key('logbook_entry_save_button')).tap();
    await $.pumpAndSettle();

    expect($('Patrol task 1'), findsOneWidget);
    expect($('Next up'), findsOneWidget);

    await $(const Key('logbook_import_json_button')).tap();
    await $.pumpAndSettle();

    await $(const Key('logbook_import_json_field')).enterText(
      '[{"activity_log":"Imported task 2", '
      '"lesson_learned":"Lesson 2","obstacles":"None"}]',
    );
    await $.pumpAndSettle();
    expect($('1 entries ready to import'), findsOneWidget);

    await $(const Key('logbook_import_confirm_button')).tap();
    await $.pumpAndSettle();
    expect($('Imported task 2'), findsOneWidget);

    // 3. Settings: update reminder/deadline and verify on dashboard.
    await $(const Key('nav_settings_tab')).tap();
    await $.pumpAndSettle();

    expect($('16:00 WIB'), findsOneWidget);
    expect($('23:30 WIB'), findsOneWidget);

    await $(const Key('settings_reminder_time_tile')).scrollTo();
    await $(const Key('settings_reminder_time_tile')).tap();
    await $.pumpAndSettle();
    await $(Icons.keyboard_outlined).tap();
    await $.pumpAndSettle();
    final reminderFields = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextFormField),
    );
    await $.tester.enterText(reminderFields.at(0), '15');
    await $.tester.enterText(reminderFields.at(1), '30');
    await $.platformAutomator.android.pressBack();
    await $.pumpAndSettle();
    await $('OK').tap();
    await $.pumpAndSettle();
    expect($('15:30 WIB'), findsOneWidget);

    await $(const Key('settings_deadline_time_tile')).scrollTo();
    await $(const Key('settings_deadline_time_tile')).tap();
    await $.pumpAndSettle();
    await $(Icons.keyboard_outlined).tap();
    await $.pumpAndSettle();
    final deadlineFields = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextFormField),
    );
    await $.tester.enterText(deadlineFields.at(0), '22');
    await $.tester.enterText(deadlineFields.at(1), '45');
    await $.platformAutomator.android.pressBack();
    await $.pumpAndSettle();
    await $('OK').tap();
    await $.pumpAndSettle();
    expect($('22:45 WIB'), findsOneWidget);

    // 4. Dashboard reflects updated schedule and next logbook entry.
    await $(const Key('nav_dashboard_tab')).tap();
    await $.pumpAndSettle();
    expect($('Reminders from 15:30 WIB, deadline 22:45 WIB'), findsOneWidget);
    expect($('Patrol task 1'), findsOneWidget);
  });
}
