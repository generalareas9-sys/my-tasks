import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/task.dart';
import 'package:my_first_app/services/recurrence_scheduler.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

TaskItem _task({
  required DateTime dueAt,
  TaskRecurrence recurrence = TaskRecurrence.daily,
  int? anchorDay,
  List<int> weekdays = const [],
  DateTime? endDate,
}) => TaskItem(
  id: 'series',
  title: 'Review notes',
  description: 'Chapter three',
  category: TaskCategory.study,
  priority: TaskPriority.high,
  createdAt: DateTime(2026, 1, 1),
  dueAt: dueAt,
  isCompleted: false,
  recurrence: recurrence,
  recurrenceWeekdays: weekdays,
  recurrenceEndDate: endDate,
  recurrenceAnchorDay: anchorDay,
  recurrenceSeriesId: 'series',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('old task data loads with recurrence and reminders disabled', () {
    final oldTask = TaskItem.fromJson({
      'id': 'old',
      'title': 'Legacy task',
      'description': '',
      'category': 'personal',
      'priority': 'medium',
      'createdAt': '2026-01-01T10:00:00.000',
      'dueAt': null,
      'isCompleted': false,
    });

    expect(oldTask.recurrence, TaskRecurrence.none);
    expect(oldTask.reminderAt, isNull);
    expect(oldTask.recurrenceWeekdays, isEmpty);
  });

  test(
    'monthly recurrence clamps month end and retains its original anchor',
    () {
      final jan31 = _task(
        dueAt: DateTime(2026, 1, 31, 9),
        recurrence: TaskRecurrence.monthly,
        anchorDay: 31,
      );

      expect(
        RecurrenceScheduler.nextDueAt(jan31, after: DateTime(2026, 1, 31, 10)),
        DateTime(2026, 2, 28, 9),
      );
      expect(
        RecurrenceScheduler.nextDueAt(jan31, after: DateTime(2026, 2, 28, 10)),
        DateTime(2026, 3, 31, 9),
      );
    },
  );

  test('weekly recurrence keeps the selected local time', () {
    final task = _task(
      dueAt: DateTime(2026, 1, 5, 9, 30),
      recurrence: TaskRecurrence.weekly,
    );

    expect(
      RecurrenceScheduler.nextDueAt(task, after: DateTime(2026, 1, 5, 10)),
      DateTime(2026, 1, 12, 9, 30),
    );
  });

  test('custom weekday recurrence skips missed days and respects end date', () {
    final now = DateTime.now();
    final dueAt = now.subtract(const Duration(days: 2));
    final targetDay = DateTime(now.year, now.month, now.day + 1);
    final task = _task(
      dueAt: dueAt,
      recurrence: TaskRecurrence.customWeekdays,
      weekdays: [targetDay.weekday],
      endDate: targetDay,
    );

    expect(
      RecurrenceScheduler.nextDueAt(task, after: now),
      DateTime(
        targetDay.year,
        targetDay.month,
        targetDay.day,
        dueAt.hour,
        dueAt.minute,
        dueAt.second,
        dueAt.millisecond,
        dueAt.microsecond,
      ),
    );
    expect(
      RecurrenceScheduler.nextDueAt(
        task.copyWith(recurrenceEndDate: DateTime(2020)),
        after: now,
      ),
      isNull,
    );
  });

  test(
    'completing a recurring task creates one persistent next occurrence',
    () async {
      final reminderService = FakeTaskReminderService();
      final controller = TaskController(reminderService: reminderService);
      await controller.load();
      final now = DateTime.now();
      await controller.addTask(
        title: 'Daily review',
        description: '',
        category: TaskCategory.work,
        priority: TaskPriority.medium,
        dueAt: now.subtract(const Duration(days: 2)),
        recurrence: TaskRecurrence.daily,
      );

      final original = controller.tasks.single;
      await controller.toggleTask(original);
      expect(controller.tasks, hasLength(2));
      expect(controller.tasks.where((task) => !task.isCompleted), hasLength(1));
      expect(controller.tasks.last.dueAt!.isAfter(now), isTrue);
      final nextId = controller.tasks.last.id;

      await controller.toggleTask(controller.tasks.first);
      await controller.toggleTask(controller.tasks.first);
      expect(controller.tasks, hasLength(2));
      expect(controller.tasks.last.id, nextId);

      final restored = TaskController(
        reminderService: FakeTaskReminderService(),
      );
      await restored.load();
      expect(restored.tasks, hasLength(2));
      expect(restored.tasks.last.recurrence, TaskRecurrence.daily);
      expect(restored.tasks.last.recurrenceSeriesId, original.id);
    },
  );

  test(
    'editing and deleting reminders replaces and cancels their schedule',
    () async {
      final reminderService = FakeTaskReminderService();
      final controller = TaskController(reminderService: reminderService);
      await controller.load();
      await controller.setNotificationsEnabled(true);
      final now = DateTime.now();
      await controller.addTask(
        title: 'Call the dentist',
        description: '',
        category: TaskCategory.personal,
        priority: TaskPriority.medium,
        dueAt: now.add(const Duration(hours: 3)),
        reminderAt: now.add(const Duration(hours: 1)),
      );
      final task = controller.tasks.single;
      expect(reminderService.scheduled[task.id]?.reminderAt, task.reminderAt);

      final updatedReminder = now.add(const Duration(hours: 2));
      await controller.updateTask(task.copyWith(reminderAt: updatedReminder));
      expect(reminderService.scheduled[task.id]?.reminderAt, updatedReminder);

      await controller.deleteTask(controller.tasks.single);
      expect(reminderService.scheduled, isEmpty);
      expect(reminderService.cancelled, contains(task.id));
      final focusAlertAt = now.add(const Duration(hours: 2));
      await reminderService.scheduleFocusCompletion(
        scheduledAt: focusAlertAt,
        title: 'Focus session complete',
        body: 'Time for a break.',
      );
      await controller.setNotificationsEnabled(false);
      expect(reminderService.cancelled, contains(task.id));
      expect(reminderService.focusScheduledAt, focusAlertAt);
    },
  );

  test('notifications remain disabled when permission is denied', () async {
    final reminderService = FakeTaskReminderService()..allowed = false;
    final controller = TaskController(reminderService: reminderService);
    await controller.load();

    expect(await controller.setNotificationsEnabled(true), isFalse);
    expect(controller.notificationsEnabled, isFalse);
    expect(reminderService.permissionRequests, 1);
  });

  test(
    'recurring reminders retain their due-time offset for the next task',
    () async {
      final reminderService = FakeTaskReminderService();
      final controller = TaskController(reminderService: reminderService);
      await controller.load();
      await controller.setNotificationsEnabled(true);
      final dueAt = DateTime.now().add(const Duration(days: 2));
      await controller.addTask(
        title: 'Weekly planning',
        description: '',
        category: TaskCategory.work,
        priority: TaskPriority.medium,
        dueAt: dueAt,
        reminderAt: dueAt.subtract(const Duration(minutes: 30)),
        recurrence: TaskRecurrence.weekly,
      );

      final current = controller.tasks.single;
      await controller.toggleTask(current);
      final next = controller.tasks.last;
      expect(next.dueAt, dueAt.add(const Duration(days: 7)));
      expect(
        next.reminderAt,
        next.dueAt!.subtract(const Duration(minutes: 30)),
      );
      expect(reminderService.scheduled.containsKey(current.id), isFalse);
      expect(reminderService.scheduled[next.id]?.reminderAt, next.reminderAt);
    },
  );
}
