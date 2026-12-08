import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/logbook/logbook.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/helpers.dart';

void main() {
  group('LogbookPoolPage', () {
    late FakeLogbookPoolRepository repository;
    late FakeJsonFilePicker filePicker;

    setUp(() {
      repository = FakeLogbookPoolRepository();
      filePicker = FakeJsonFilePicker();
    });

    testWidgets('renders empty state and adds an entry via dialog', (
      tester,
    ) async {
      await tester.pumpApp(
        BlocProvider<LogbookPoolBloc>(
          create: (_) =>
              LogbookPoolBloc(repository: repository, filePicker: filePicker)
                ..add(const LogbookPoolLoadRequested()),
          child: const LogbookPoolView(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No logbook entries yet'), findsOneWidget);

      await tester.tap(find.byKey(const Key('logbook_add_entry_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('logbook_activity_field')),
        'Built Flutter UI',
      );
      await tester.enterText(
        find.byKey(const Key('logbook_lesson_field')),
        'Learned Bloc state modeling',
      );
      await tester.enterText(
        find.byKey(const Key('logbook_obstacles_field')),
        'None',
      );
      await tester.tap(find.byKey(const Key('logbook_entry_save_button')));
      await tester.pumpAndSettle();

      expect(find.text('Built Flutter UI'), findsOneWidget);
      expect(find.text('Next up'), findsOneWidget);
    });

    testWidgets('edits and deletes an existing entry', (tester) async {
      await repository.addEntry(
        activityLog: 'Initial activity',
        lessonLearned: 'Initial lesson',
        obstacles: 'None',
      );

      await tester.pumpApp(
        BlocProvider<LogbookPoolBloc>(
          create: (_) =>
              LogbookPoolBloc(repository: repository, filePicker: filePicker)
                ..add(const LogbookPoolLoadRequested()),
          child: const LogbookPoolView(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Initial activity'), findsOneWidget);

      await tester.tap(find.byKey(const Key('logbook_edit_fake-logbook-1')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('logbook_activity_field')),
        'Updated activity',
      );
      await tester.tap(find.byKey(const Key('logbook_entry_save_button')));
      await tester.pumpAndSettle();

      expect(find.text('Updated activity'), findsOneWidget);

      await tester.tap(find.byKey(const Key('logbook_delete_fake-logbook-1')));
      await tester.pumpAndSettle();

      expect(find.text('No logbook entries yet'), findsOneWidget);
    });

    testWidgets('imports JSON via paste and shows preview count', (
      tester,
    ) async {
      await tester.pumpApp(
        BlocProvider<LogbookPoolBloc>(
          create: (_) =>
              LogbookPoolBloc(repository: repository, filePicker: filePicker)
                ..add(const LogbookPoolLoadRequested()),
          child: const LogbookPoolView(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('logbook_import_json_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('logbook_import_json_field')),
        '[{"activity_log":"Imported task", '
        '"lesson_learned":"Lesson","obstacles":"None"}]',
      );
      await tester.pumpAndSettle();

      expect(find.text('1 entries ready to import'), findsOneWidget);

      await tester.tap(find.byKey(const Key('logbook_import_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.text('Imported task'), findsOneWidget);
      expect(find.text('Imported 1 entries into the pool.'), findsOneWidget);
    });
  });
}
