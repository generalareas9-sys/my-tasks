import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/section_appearance.dart';
import 'package:my_first_app/models/task.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'task workflow, color, and section appearance persist locally',
    () async {
      final controller = TaskController(
        reminderService: FakeTaskReminderService(),
      );
      await controller.load();
      await controller.addTask(
        title: 'Prepare presentation',
        description: 'Outline the key points',
        category: TaskCategory.work,
        priority: TaskPriority.high,
        dueAt: null,
        isInProgress: true,
        colorValue: 0xFF3688C8,
        tags: const ['planning'],
      );
      await controller.setSectionBackground(
        AppSection.tasks,
        SectionBackgroundStyle.gradient,
      );

      final restored = TaskController(
        reminderService: FakeTaskReminderService(),
      );
      await restored.load();

      expect(restored.tasks.single.status, TaskWorkflowStatus.inProgress);
      expect(restored.tasks.single.colorValue, 0xFF3688C8);
      expect(restored.tasks.single.tags, ['planning']);
      expect(restored.inProgressCount, 1);
      expect(restored.pendingCount, 0);
      expect(
        restored.backgroundFor(AppSection.tasks),
        SectionBackgroundStyle.gradient,
      );

      await restored.setTaskInProgress(restored.tasks.single.id, false);
      expect(restored.tasks.single.status, TaskWorkflowStatus.pending);
      await restored.toggleTask(restored.tasks.single);
      expect(restored.tasks.single.status, TaskWorkflowStatus.completed);
      expect(restored.tasks.single.isInProgress, isFalse);
    },
  );
}
