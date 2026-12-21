import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_first_app/main.dart';
import 'package:my_first_app/services/focus_controller.dart';
import 'package:my_first_app/services/notes_controller.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:my_first_app/widgets/note_table_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('can create, search, archive, and delete notes', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final reminderService = FakeTaskReminderService();
    final taskController = TaskController(reminderService: reminderService);
    final focusController = FocusController(reminderService: reminderService);
    final notesController = NotesController();
    await taskController.load();
    await focusController.load();
    await notesController.load();
    addTearDown(taskController.dispose);
    addTearDown(focusController.dispose);
    addTearDown(notesController.dispose);

    await tester.pumpWidget(
      MyTasksApp(
        controller: taskController,
        focusController: focusController,
        notesController: notesController,
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notes'));
    await tester.pumpAndSettle();
    expect(find.text('Your notes'), findsOneWidget);

    await tester.tap(find.byTooltip('Manage note folders'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('note-folder-name-0')),
      'Trips',
    );
    await tester.tap(find.text('Add folder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('new-note-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('note-title')),
      'Trip ideas',
    );
    await tester.enterText(
      find.byKey(const ValueKey('note-content')),
      'Visit the coast',
    );
    final contentController = tester
        .widget<TextField>(find.byKey(const ValueKey('note-content')))
        .controller!;
    contentController.selection = const TextSelection(
      baseOffset: 0,
      extentOffset: 5,
    );
    await tester.ensureVisible(find.byTooltip('Bold'));
    await tester.tap(find.byTooltip('Bold'));
    await tester.pumpAndSettle();
    expect(contentController.text, '**Visit** the coast');
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(contentController.text, 'Visit the coast');
    await tester.tap(find.byTooltip('Redo'));
    await tester.pumpAndSettle();
    expect(contentController.text, '**Visit** the coast');
    await tester.tap(find.byTooltip('Preview formatting'));
    await tester.pumpAndSettle();
    expect(find.text('Visit the coast'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit note'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('add-note-table')));
    await tester.tap(find.byKey(const ValueKey('add-note-table')));
    await tester.pumpAndSettle();
    final tableId = tester
        .widget<NoteTableEditor>(find.byType(NoteTableEditor).first)
        .table
        .id;
    expect(tableId, isNotEmpty);
    await tester.ensureVisible(
      find.byKey(ValueKey('note-table-$tableId-header-0')),
    );
    await tester.enterText(
      find.byKey(ValueKey('note-table-$tableId-header-0')),
      'Place',
    );
    await tester.enterText(
      find.byKey(ValueKey('note-table-$tableId-cell-0-0')),
      'Tokyo',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('note-category-1')));
    await tester.tap(find.byKey(const ValueKey('note-category-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trips').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('note-tags')));
    await tester.enterText(
      find.byKey(const ValueKey('note-tags')),
      'idea, fun',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(notesController.notes.single.title, 'Trip ideas');
    expect(notesController.notes.single.tables.single.columns.first, 'Place');
    expect(
      notesController.notes.single.tables.single.rows.first.first,
      'Tokyo',
    );

    tester.testTextInput.hide();
    await tester.tap(find.byKey(const ValueKey('save-note-button')));
    await tester.pumpAndSettle();
    expect(find.text('Trip ideas'), findsOneWidget);
    expect(find.text('Trips'), findsAtLeastNWidgets(1));
    expect(find.text('#idea'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('notes-search')), 'coast');
    await tester.pumpAndSettle();
    expect(find.text('Trip ideas'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('notes-search')),
      'no match',
    );
    await tester.pumpAndSettle();
    expect(find.text('No matching notes'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('notes-search')), '');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Note actions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pin to top'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Pinned'));
    await tester.pumpAndSettle();
    expect(find.text('Trip ideas'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Pinned'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Note actions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Trip ideas'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, 'Archived'));
    await tester.pumpAndSettle();
    expect(find.text('Trip ideas'), findsOneWidget);

    await tester.tap(find.byTooltip('Note actions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this note?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(notesController.notes, isEmpty);
  });
}
