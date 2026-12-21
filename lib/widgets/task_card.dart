import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../services/task_controller.dart';
import 'note_formatting_toolbar.dart';
import 'subtask_checklist.dart';
import 'task_form.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({required this.task, required this.controller, super.key});

  final TaskItem task;
  final TaskController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dueDate = task.dueAt;
    final accent = task.colorValue == null
        ? task.priority.color
        : Color(task.colorValue!);
    final cardColor = task.isCompleted
        ? theme.colorScheme.surfaceContainerLow
        : accent.withValues(
            alpha: theme.brightness == Brightness.dark ? .09 : .055,
          );
    return Card(
      color: cardColor,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _showDetails(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 14, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3,
                height: 42,
                margin: const EdgeInsets.only(top: 5, right: 9),
                decoration: BoxDecoration(
                  color: task.isCompleted
                      ? theme.colorScheme.outlineVariant
                      : task.isOverdue
                      ? theme.colorScheme.error
                      : accent,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Checkbox.adaptive(
                value: task.isCompleted,
                onChanged: (_) => controller.toggleTask(task),
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.isCompleted
                            ? theme.colorScheme.onSurfaceVariant
                            : null,
                      ),
                    ),
                    if (task.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        plainTextFromMarkup(task.description),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (task.subtasks.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.checklist_rounded,
                            size: 15,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${task.completedSubtaskCount}/${task.subtasks.length}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: task.subtaskProgress,
                              minHeight: 3,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Tag(
                          label: task.category.label,
                          background: theme.colorScheme.primaryContainer,
                          foreground: theme.colorScheme.onPrimaryContainer,
                        ),
                        _Tag(
                          label: task.priority.label,
                          background: task.priority.color.withValues(
                            alpha: .13,
                          ),
                          foreground: task.priority.color,
                        ),
                        _Tag(
                          label: switch (task.status) {
                            TaskWorkflowStatus.pending => 'Pending',
                            TaskWorkflowStatus.inProgress => 'In progress',
                            TaskWorkflowStatus.completed => 'Completed',
                          },
                          background:
                              task.status == TaskWorkflowStatus.inProgress
                              ? theme.colorScheme.secondaryContainer
                              : task.status == TaskWorkflowStatus.completed
                              ? theme.colorScheme.surfaceContainerHigh
                              : theme.colorScheme.surfaceContainer,
                          foreground:
                              task.status == TaskWorkflowStatus.inProgress
                              ? theme.colorScheme.onSecondaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        ...task.tags.map(
                          (tag) => _Tag(
                            label: '#$tag',
                            background: theme.colorScheme.surfaceContainer,
                            foreground: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (dueDate != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 14,
                                color: task.isOverdue
                                    ? theme.colorScheme.error
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _formatDue(context, dueDate),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: task.isOverdue
                                      ? theme.colorScheme.error
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        if (task.reminderAt != null)
                          _Tag(
                            label:
                                'Reminder · ${_formatDue(context, task.reminderAt!)}',
                            background: theme.colorScheme.secondaryContainer,
                            foreground: theme.colorScheme.onSecondaryContainer,
                          ),
                        if (task.recurrence != TaskRecurrence.none)
                          _Tag(
                            label:
                                task.recurrence == TaskRecurrence.customWeekdays
                                ? 'Custom weekdays'
                                : task.recurrence.label,
                            background: theme.colorScheme.primaryContainer,
                            foreground: theme.colorScheme.onPrimaryContainer,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDue(BuildContext context, DateTime date) {
    final today = DateTime.now();
    final sameDay =
        date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    final day = sameDay ? 'Today' : '${date.day}/${date.month}';
    return '$day · ${TimeOfDay.fromDateTime(date).format(context)}';
  }

  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                task.title,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Text(
                task.description.isEmpty
                    ? 'No description added.'
                    : task.description,
              ),
              const SizedBox(height: 16),
              Text(
                '${task.category.label}  ·  ${task.priority.label} priority',
              ),
              if (task.dueAt != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Due ${MaterialLocalizations.of(context).formatMediumDate(task.dueAt!)} · '
                  '${TimeOfDay.fromDateTime(task.dueAt!).format(context)}',
                ),
              ],
              if (task.reminderAt != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Reminder ${MaterialLocalizations.of(context).formatMediumDate(task.reminderAt!)} · '
                  '${TimeOfDay.fromDateTime(task.reminderAt!).format(context)}',
                ),
              ],
              if (task.recurrence != TaskRecurrence.none) ...[
                const SizedBox(height: 6),
                Text(
                  'Repeats ${task.recurrence.label.toLowerCase()}'
                  '${task.recurrence == TaskRecurrence.customWeekdays ? ' · ${_weekdayNames(task.recurrenceWeekdays)}' : ''}',
                ),
                if (task.recurrenceEndDate != null)
                  Text(
                    'Until ${MaterialLocalizations.of(context).formatMediumDate(task.recurrenceEndDate!)}',
                  ),
              ],
              const SizedBox(height: 16),
              SubtaskChecklist(
                subtasks: task.subtasks,
                onChanged: (subtasks) =>
                    controller.updateSubtasks(task.id, subtasks),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(sheetContext);
                        await showTaskForm(context, controller, task: task);
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        controller.toggleTask(task);
                        Navigator.pop(sheetContext);
                      },
                      icon: Icon(
                        task.isCompleted
                            ? Icons.undo_rounded
                            : Icons.check_rounded,
                      ),
                      label: Text(task.isCompleted ? 'Restore' : 'Complete'),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete task',
                    onPressed: () async {
                      Navigator.pop(sheetContext);
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('Delete task?'),
                          content: const Text(
                            'This task will be permanently removed.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) await controller.deleteTask(task);
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _weekdayNames(List<int> weekdays) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return weekdays.map((day) => names[day - 1]).join(', ');
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
    ),
  );
}
