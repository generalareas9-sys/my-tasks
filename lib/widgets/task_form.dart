import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../services/task_controller.dart';
import 'note_formatting_toolbar.dart';
import 'subtask_checklist.dart';

Future<void> showTaskForm(
  BuildContext context,
  TaskController controller, {
  TaskItem? task,
  DateTime? suggestedDate,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => DraggableScrollableSheet(
    initialChildSize: 0.92,
    minChildSize: 0.6,
    maxChildSize: 0.96,
    expand: false,
    builder: (context, scrollController) => _TaskForm(
      controller: controller,
      task: task,
      suggestedDate: suggestedDate,
      scrollController: scrollController,
    ),
  ),
);

class _TaskForm extends StatefulWidget {
  const _TaskForm({
    required this.controller,
    required this.scrollController,
    this.task,
    this.suggestedDate,
  });

  final TaskController controller;
  final ScrollController scrollController;
  final TaskItem? task;
  final DateTime? suggestedDate;

  @override
  State<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<_TaskForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _tagsController;
  late TaskCategory _category;
  late TaskPriority _priority;
  TaskWorkflowStatus _status = TaskWorkflowStatus.pending;
  int? _colorValue;
  DateTime? _dueAt;
  DateTime? _reminderAt;
  DateTime? _recurrenceEndDate;
  TaskRecurrence _recurrence = TaskRecurrence.none;
  List<int> _recurrenceWeekdays = [];
  List<SubtaskItem> _subtasks = [];
  bool _hasDueDate = false;
  bool _hasReminder = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _titleController = TextEditingController(text: task?.title ?? '');
    _descriptionController = TextEditingController(
      text: task?.description ?? '',
    );
    _tagsController = TextEditingController(text: task?.tags.join(', ') ?? '');
    _category = task?.category ?? TaskCategory.personal;
    _priority = task?.priority ?? TaskPriority.medium;
    _status = task?.status ?? TaskWorkflowStatus.pending;
    _colorValue = task?.colorValue;
    _dueAt = task?.dueAt ?? widget.suggestedDate;
    _hasDueDate = _dueAt != null;
    _reminderAt = task?.reminderAt;
    _hasReminder = _reminderAt != null;
    _recurrence = task?.recurrence ?? TaskRecurrence.none;
    _recurrenceWeekdays = List.of(task?.recurrenceWeekdays ?? const []);
    _recurrenceEndDate = task?.recurrenceEndDate;
    _subtasks = List.of(task?.subtasks ?? const []);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 1);
    final lastDate = DateTime(now.year + 10);
    final current = _dueAt ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(firstDate)
          ? firstDate
          : current.isAfter(lastDate)
          ? lastDate
          : current,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null) return;
    setState(() {
      _dueAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _dueAt?.hour ?? 9,
        _dueAt?.minute ?? 0,
      );
      _hasDueDate = true;
    });
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueAt ?? DateTime.now()),
    );
    if (picked == null) return;
    final base = _dueAt ?? DateTime.now();
    setState(() {
      _dueAt = DateTime(
        base.year,
        base.month,
        base.day,
        picked.hour,
        picked.minute,
      );
      _hasDueDate = true;
    });
  }

  Future<void> _selectReminderDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 1);
    final lastDate = DateTime(now.year + 10);
    final current = _reminderAt ?? now.add(const Duration(hours: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(firstDate)
          ? now
          : current.isAfter(lastDate)
          ? lastDate
          : current,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null) return;
    setState(() {
      _reminderAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _reminderAt?.hour ?? 9,
        _reminderAt?.minute ?? 0,
      );
      _hasReminder = true;
    });
  }

  Future<void> _selectReminderTime() async {
    final current = _reminderAt ?? DateTime.now().add(const Duration(hours: 1));
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (picked == null) return;
    setState(() {
      _reminderAt = DateTime(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      );
      _hasReminder = true;
    });
  }

  Future<void> _selectRecurrenceEndDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 1);
    final lastDate = DateTime(now.year + 10);
    final current = _recurrenceEndDate ?? _dueAt ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(firstDate)
          ? firstDate
          : current.isAfter(lastDate)
          ? lastDate
          : current,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null) setState(() => _recurrenceEndDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final reminderAt = _hasReminder ? _reminderAt : null;
    if (_recurrence != TaskRecurrence.none && !_hasDueDate) {
      _showValidationMessage('Add a due date for a recurring task.');
      return;
    }
    if (_recurrence == TaskRecurrence.customWeekdays &&
        _recurrenceWeekdays.isEmpty) {
      _showValidationMessage('Choose at least one weekday.');
      return;
    }
    if (reminderAt != null && !reminderAt.isAfter(DateTime.now())) {
      _showValidationMessage('Choose a reminder time in the future.');
      return;
    }
    if (reminderAt != null &&
        _hasDueDate &&
        _dueAt != null &&
        reminderAt.isAfter(_dueAt!)) {
      _showValidationMessage('A reminder must be set before the due time.');
      return;
    }
    if (_recurrence != TaskRecurrence.none &&
        _hasDueDate &&
        _recurrenceEndDate != null &&
        _dueAt != null &&
        DateTime(
          _recurrenceEndDate!.year,
          _recurrenceEndDate!.month,
          _recurrenceEndDate!.day,
        ).isBefore(DateTime(_dueAt!.year, _dueAt!.month, _dueAt!.day))) {
      _showValidationMessage('Repeat until must be on or after the due date.');
      return;
    }
    setState(() => _saving = true);
    final dueAt = _hasDueDate ? _dueAt : null;
    final task = widget.task;
    try {
      if (task == null) {
        await widget.controller.addTask(
          title: _titleController.text,
          description: _descriptionController.text,
          tags: _tags,
          category: _category,
          priority: _priority,
          dueAt: dueAt,
          isInProgress: _status == TaskWorkflowStatus.inProgress,
          colorValue: _colorValue,
          reminderAt: reminderAt,
          recurrence: _recurrence,
          recurrenceWeekdays: _recurrenceWeekdays,
          recurrenceEndDate: _recurrenceEndDate,
          subtasks: _subtasks,
        );
      } else {
        await widget.controller.updateTask(
          task.copyWith(
            title: _titleController.text.trim(),
            description: _descriptionController.text.trim(),
            tags: _tags,
            category: _category,
            priority: _priority,
            isCompleted: _status == TaskWorkflowStatus.completed,
            completedAt: _status == TaskWorkflowStatus.completed
                ? task.completedAt ?? DateTime.now()
                : null,
            clearCompletedAt: _status != TaskWorkflowStatus.completed,
            isInProgress: _status == TaskWorkflowStatus.inProgress,
            colorValue: _colorValue,
            clearColorValue: _colorValue == null,
            dueAt: dueAt,
            clearDueDate: !_hasDueDate,
            reminderAt: reminderAt,
            clearReminder: reminderAt == null,
            recurrence: _recurrence,
            recurrenceWeekdays: _recurrenceWeekdays,
            recurrenceEndDate: _recurrenceEndDate,
            clearRecurrenceEndDate: _recurrenceEndDate == null,
            recurrenceSeriesId: _recurrence == TaskRecurrence.none
                ? null
                : task.recurrenceSeriesId ?? task.id,
            clearRecurrenceSeries: _recurrence == TaskRecurrence.none,
            recurrenceAnchorDay: _dueAt?.day,
            clearRecurrenceAnchorDay: _recurrence == TaskRecurrence.none,
            clearReminderOffset: reminderAt == null,
            subtasks: _subtasks,
          ),
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) _showValidationMessage('Could not save task: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showValidationMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  List<String> get _tags => _tagsController.text
      .split(',')
      .map((tag) => tag.trim().replaceFirst(RegExp(r'^#'), ''))
      .where((tag) => tag.isNotEmpty)
      .toSet()
      .toList();

  String _dateLabel(DateTime date) => '${date.day}/${date.month}/${date.year}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 22,
        right: 22,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          key: const ValueKey('task-form-scroll'),
          controller: widget.scrollController,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                widget.task == null ? 'Create a task' : 'Edit task',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Task title',
                  hintText: 'What needs to get done?',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Please enter a task title'
                    : null,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('task-tags'),
                controller: _tagsController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Tags',
                  hintText: 'Planning, follow-up',
                  prefixIcon: Icon(Icons.sell_outlined),
                  helperText: 'Separate tags with commas',
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: NoteFormattingToolbar(
                    key: const ValueKey('task-description-formatting'),
                    controller: _descriptionController,
                    onChanged: (_) {},
                  ),
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descriptionController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<TaskCategory>(
                      initialValue: _category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: TaskCategory.values
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item.label),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          setState(() => _category = value ?? _category),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<TaskPriority>(
                      initialValue: _priority,
                      decoration: const InputDecoration(labelText: 'Priority'),
                      items: TaskPriority.values
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item.label),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          setState(() => _priority = value ?? _priority),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<TaskWorkflowStatus>(
                key: const ValueKey('task-workflow-status'),
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  prefixIcon: Icon(Icons.track_changes_rounded),
                ),
                items: const [
                  DropdownMenuItem(
                    value: TaskWorkflowStatus.pending,
                    child: Text('Pending'),
                  ),
                  DropdownMenuItem(
                    value: TaskWorkflowStatus.inProgress,
                    child: Text('In progress'),
                  ),
                  DropdownMenuItem(
                    value: TaskWorkflowStatus.completed,
                    child: Text('Completed'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _status = value);
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Task color',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 10,
                children: [
                  _TaskColorOption(
                    color: null,
                    selected: _colorValue == null,
                    onTap: () => setState(() => _colorValue = null),
                  ),
                  for (final color in const [
                    Color(0xFF7048D8),
                    Color(0xFF3688C8),
                    Color(0xFF36866B),
                    Color(0xFFD18A24),
                    Color(0xFFD65353),
                  ])
                    _TaskColorOption(
                      color: color,
                      selected: _colorValue == color.toARGB32(),
                      onTap: () =>
                          setState(() => _colorValue = color.toARGB32()),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Add a due date'),
                value: _hasDueDate,
                onChanged: (value) {
                  setState(() {
                    _hasDueDate = value;
                    _dueAt ??= DateTime.now();
                  });
                },
              ),
              if (_hasDueDate) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _selectDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(_dateLabel(_dueAt ?? DateTime.now())),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _selectTime,
                        icon: const Icon(Icons.schedule_outlined),
                        label: Text(
                          TimeOfDay.fromDateTime(_dueAt ?? DateTime.now())
                              .format(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.notifications_active_outlined),
                title: const Text('Reminder'),
                subtitle: Text(
                  widget.controller.notificationsEnabled
                      ? 'Choose when My Tasks should notify you.'
                      : 'Enable notifications in Settings to receive it.',
                ),
                value: _hasReminder,
                onChanged: (value) {
                  setState(() {
                    _hasReminder = value;
                    if (value) {
                      final dueReminder = _dueAt?.subtract(
                        const Duration(minutes: 15),
                      );
                      _reminderAt =
                          _reminderAt ??
                          (dueReminder != null &&
                                  dueReminder.isAfter(DateTime.now())
                              ? dueReminder
                              : DateTime.now().add(const Duration(hours: 1)));
                    }
                  });
                },
              ),
              if (_hasReminder) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _selectReminderDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(_dateLabel(_reminderAt ?? DateTime.now())),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _selectReminderTime,
                        icon: const Icon(Icons.alarm_rounded),
                        label: Text(
                          TimeOfDay.fromDateTime(_reminderAt ?? DateTime.now())
                              .format(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<TaskRecurrence>(
                initialValue: _recurrence,
                decoration: const InputDecoration(labelText: 'Repeat'),
                items: TaskRecurrence.values
                    .map(
                      (item) => DropdownMenuItem(
                        value: item,
                        child: Text(item.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _recurrence = value;
                    if (value == TaskRecurrence.customWeekdays &&
                        _recurrenceWeekdays.isEmpty &&
                        _dueAt != null) {
                      _recurrenceWeekdays = [_dueAt!.weekday];
                    }
                  });
                },
              ),
              if (_recurrence != TaskRecurrence.none) ...[
                if (_recurrence == TaskRecurrence.customWeekdays) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 7,
                    runSpacing: 4,
                    children: [
                      for (
                        var weekday = DateTime.monday;
                        weekday <= DateTime.sunday;
                        weekday++
                      )
                        ChoiceChip(
                          label: Text(
                            const [
                              'Mon',
                              'Tue',
                              'Wed',
                              'Thu',
                              'Fri',
                              'Sat',
                              'Sun',
                            ][weekday - 1],
                          ),
                          selected: _recurrenceWeekdays.contains(weekday),
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _recurrenceWeekdays = [
                                  ..._recurrenceWeekdays,
                                  weekday,
                                ]..sort();
                              } else {
                                _recurrenceWeekdays = _recurrenceWeekdays
                                    .where((day) => day != weekday)
                                    .toList();
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _selectRecurrenceEndDate,
                        icon: const Icon(Icons.event_repeat_rounded),
                        label: Text(
                          _recurrenceEndDate == null
                              ? 'No end date'
                              : 'Until ${_dateLabel(_recurrenceEndDate!)}',
                        ),
                      ),
                    ),
                    if (_recurrenceEndDate != null)
                      IconButton(
                        tooltip: 'Clear repeat end date',
                        onPressed: () =>
                            setState(() => _recurrenceEndDate = null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
                if (!_hasDueDate)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Add a due date to create recurring occurrences.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              SubtaskChecklist(
                subtasks: _subtasks,
                onChanged: (subtasks) async {
                  if (mounted) setState(() => _subtasks = subtasks);
                },
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Text(
                      _saving
                          ? 'Saving...'
                          : widget.task == null
                          ? 'Create task'
                          : 'Save changes',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskColorOption extends StatelessWidget {
  const _TaskColorOption({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: color == null ? 'Use priority color' : 'Set task color',
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color ?? Theme.of(context).colorScheme.surfaceContainerHigh,
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.onSurface
                : Theme.of(context).colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: color == null
            ? Icon(
                Icons.format_color_reset_rounded,
                size: 19,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              )
            : selected
            ? const Icon(Icons.check_rounded, color: Colors.white, size: 19)
            : null,
      ),
    ),
  );
}
