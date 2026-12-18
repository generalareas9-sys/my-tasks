import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_first_app/models/task.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:my_first_app/widgets/subtask_checklist.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('legacy task data defaults to an empty checklist', () {
    final task = TaskItem.fromJson({
      'id': 'legacy',
      'title': 'Legacy task',
      'description': '',
      'category': 'personal',
      'priority': 'medium',
      'createdAt': '2026-01-01T10:00:00.000',
      'dueAt': null,
      'isCompleted': false,
    });

    expect(task.subtasks, isEmpty);
    expect(task.subtaskProgress, 0);
  });

  test(
    'subtasks persist in order and progress survives parent completion',
    () async {
      final controller = TaskController(
        reminderService: FakeTaskReminderService(),
      );
      await controller.load();
      final now = DateTime.now();
      final first = SubtaskItem(id: 'first', title: 'Draft', createdAt: now);
      final second = SubtaskItem(
        id: 'second',
        title: 'Review',
        createdAt: now,
        isCompleted: true,
      );
      await controller.addTask(
        title: 'Write report',
        description: '',
        category: TaskCategory.work,
        priority: TaskPriority.medium,
        dueAt: null,
        subtasks: [first, second],
      );
      final task = controller.tasks.single;
      expect(task.completedSubtaskCount, 1);
      expect(task.subtaskProgress, 0.5);

      final editedFirst = first.copyWith(title: 'Draft outline');
      await controller.updateSubtasks(task.id, [second, editedFirst]);
      await controller.toggleTask(task);
      expect(controller.tasks.single.isCompleted, isTrue);
      expect(controller.tasks.single.subtasks.first.isCompleted, isTrue);
      expect(controller.tasks.single.subtasks.last.isCompleted, isFalse);

      await controller.toggleTask(controller.tasks.single);
      expect(controller.tasks.single.isCompleted, isFalse);
      expect(controller.tasks.single.subtasks.last.title, 'Draft outline');

      final restored = TaskController(
        reminderService: FakeTaskReminderService(),
      );
      await restored.load();
      expect(restored.tasks.single.subtasks.map((item) => item.id), [
        'second',
        'first',
      ]);
      expect(restored.tasks.single.subtaskProgress, 0.5);
    },
  );

  test(
    'recurring occurrence gets a fresh incomplete copy of its checklist',
    () async {
      final controller = TaskController(
        reminderService: FakeTaskReminderService(),
      );
      await controller.load();
      final now = DateTime.now();
      await controller.addTask(
        title: 'Daily planning',
        description: '',
        category: TaskCategory.personal,
        priority: TaskPriority.low,
        dueAt: now.add(const Duration(days: 2)),
        recurrence: TaskRecurrence.daily,
        subtasks: [
          SubtaskItem(
            id: 'write',
            title: 'Write priorities',
            createdAt: now,
            isCompleted: true,
          ),
          SubtaskItem(id: 'review', title: 'Review calendar', createdAt: now),
        ],
      );

      await controller.toggleTask(controller.tasks.single);
      final next = controller.tasks.last;
      expect(next.subtasks.map((item) => item.title), [
        'Write priorities',
        'Review calendar',
      ]);
      expect(next.subtasks.every((item) => !item.isCompleted), isTrue);
      expect(next.subtasks.map((item) => item.id).toSet().length, 2);
      expect(next.subtaskProgress, 0);
    },
  );

  testWidgets('checklist supports adding, editing, deleting and reordering', (
    tester,
  ) async {
    var changed = <SubtaskItem>[
      SubtaskItem(id: 'one', title: 'First step', createdAt: DateTime(2026)),
      SubtaskItem(id: 'two', title: 'Second step', createdAt: DateTime(2026)),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SubtaskChecklist(
            subtasks: changed,
            onChanged: (items) async => changed = items,
          ),
        ),
      ),
    );
    expect(find.text('0 of 2 complete'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('subtask-checkbox-one')));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 complete'), findsOneWidget);
    expect(changed.first.isCompleted, isTrue);

    await tester.tap(find.byKey(const ValueKey('add-subtask')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Third step');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(find.text('Third step'), findsOneWidget);
    expect(changed, hasLength(3));

    final third = changed.last;
    await tester.tap(find.byKey(ValueKey('edit-subtask-${third.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Final step');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(changed.last.title, 'Final step');

    await tester.tap(find.byKey(ValueKey('delete-subtask-${third.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(changed, hasLength(2));

    final list = tester.widget<ReorderableListView>(
      find.byType(ReorderableListView),
    );
    list.onReorderItem!(0, 1);
    await tester.pumpAndSettle();
    expect(changed.map((item) => item.id), ['two', 'one']);
  });
}
