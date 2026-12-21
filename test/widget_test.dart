import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/main.dart';
import 'package:my_first_app/models/task.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:my_first_app/widgets/task_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('tasks persist when the controller is recreated', () async {
    final controller = TaskController(
      reminderService: FakeTaskReminderService(),
    );
    await controller.load();
    expect(controller.themeMode, ThemeMode.dark);
    await controller.addTask(
      title: 'Review notes',
      description: 'Chapter three',
      category: TaskCategory.study,
      priority: TaskPriority.high,
      dueAt: DateTime(2026, 12, 18, 9),
    );

    final restored = TaskController(reminderService: FakeTaskReminderService());
    await restored.load();

    expect(restored.tasks, hasLength(1));
    expect(restored.tasks.single.title, 'Review notes');
    expect(restored.tasks.single.category, TaskCategory.study);
    expect(restored.tasks.single.priority, TaskPriority.high);
    expect(restored.tasks.single.dueAt, DateTime(2026, 12, 18, 9));

    await restored.updateTask(
      restored.tasks.single.copyWith(title: 'Updated notes'),
    );
    expect(restored.tasks.single.title, 'Updated notes');
    await restored.deleteTask(restored.tasks.single);
    expect(restored.tasks, isEmpty);

    await restored.setThemeMode(ThemeMode.dark);
    final settings = TaskController(reminderService: FakeTaskReminderService());
    await settings.load();
    expect(settings.themeMode, ThemeMode.dark);
  });

  testWidgets('can create and complete a task from the app', (tester) async {
    final controller = TaskController(
      reminderService: FakeTaskReminderService(),
    );
    await controller.load();
    await tester.pumpWidget(MyTasksApp(controller: controller));
    expect(find.text('My Tasks'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.text('Your tasks'), findsOneWidget);
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'What needs to get done?'),
      'Call the dentist',
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('add-subtask')),
      250,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('task-form-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const ValueKey('add-subtask')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).last,
      'Book an appointment',
    );
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create task'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create task'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(TaskCard),
        matching: find.text('Call the dentist'),
      ),
      findsOneWidget,
    );
    expect(find.text('0/1'), findsOneWidget);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(controller.completedCount, 1);
    expect(controller.tasks.single.subtasks.single.isCompleted, isFalse);

    await tester.enterText(
      find.byKey(const ValueKey('tasks-search')),
      'no matching task',
    );
    await tester.pumpAndSettle();
    expect(find.text('No matching tasks'), findsOneWidget);

    await tester.tap(find.text('Home').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('home-search')),
      'Call the dentist',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('tasks-search')))
          .controller
          ?.text,
      'Call the dentist',
    );
    expect(
      find.descendant(
        of: find.byType(TaskCard),
        matching: find.text('Call the dentist'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Calendar').first);
    await tester.pumpAndSettle();
    expect(find.text('Plan your days, one task at a time.'), findsOneWidget);

    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(controller.themeMode, ThemeMode.dark);
  });

  testWidgets('offers recovery when saved task data cannot be decoded', (
    tester,
  ) async {
    final previousErrorHandler = FlutterError.onError;
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = previousErrorHandler);
    SharedPreferences.setMockInitialValues({
      'my_tasks_items_v1': '{invalid json',
    });
    final controller = TaskController(
      reminderService: FakeTaskReminderService(),
    );

    await tester.pumpWidget(MyTasksApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Saved data could not be loaded'), findsOneWidget);
    expect(
      find.textContaining('Your saved data has not been deleted.'),
      findsOneWidget,
    );
    expect(find.text('Restore from backup'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
