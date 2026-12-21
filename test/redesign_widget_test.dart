import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_first_app/main.dart';
import 'package:my_first_app/models/section_appearance.dart';
import 'package:my_first_app/models/task.dart';
import 'package:my_first_app/services/focus_controller.dart';
import 'package:my_first_app/services/notes_controller.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('phone navigation and task list preserve status workflows', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final reminderService = FakeTaskReminderService();
    final tasks = TaskController(reminderService: reminderService);
    final focus = FocusController(reminderService: reminderService);
    final notes = NotesController();
    await tasks.load();
    await focus.load();
    await notes.load();
    await tasks.addTask(
      title: 'Prepare presentation',
      description: 'Outline the key points',
      category: TaskCategory.work,
      priority: TaskPriority.high,
      dueAt: null,
      isInProgress: true,
      colorValue: 0xFF3688C8,
      tags: const ['planning'],
    );
    addTearDown(tasks.dispose);
    addTearDown(focus.dispose);
    addTearDown(notes.dispose);

    await tester.pumpWidget(
      MyTasksApp(
        controller: tasks,
        focusController: focus,
        notesController: notes,
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('In progress'), findsWidgets);
    expect(find.text('#planning'), findsOneWidget);
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('task-layout-selector')), findsOneWidget);
    await tester.tap(find.byTooltip('Change task status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pending').last);
    await tester.pumpAndSettle();
    expect(tasks.tasks.single.status, TaskWorkflowStatus.pending);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Section backgrounds'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(const ValueKey('tasks-solid')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gradient').last);
    await tester.pumpAndSettle();
    expect(
      tasks.backgroundFor(AppSection.tasks),
      SectionBackgroundStyle.gradient,
    );

    tester.view.physicalSize = const Size(860, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
