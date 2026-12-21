import 'package:material_ui/material_ui.dart';

enum TaskPriority { high, medium, low }

enum TaskCategory { personal, work, study, shopping, health, other }

enum TaskWorkflowStatus { pending, inProgress, completed }

enum TaskRecurrence { none, daily, weekly, monthly, customWeekdays }

extension TaskRecurrenceLabel on TaskRecurrence {
  String get label => switch (this) {
    TaskRecurrence.none => 'Does not repeat',
    TaskRecurrence.daily => 'Every day',
    TaskRecurrence.weekly => 'Every week',
    TaskRecurrence.monthly => 'Every month',
    TaskRecurrence.customWeekdays => 'Custom weekdays',
  };
}

extension TaskPriorityLabel on TaskPriority {
  String get label => switch (this) {
    TaskPriority.high => 'High',
    TaskPriority.medium => 'Medium',
    TaskPriority.low => 'Low',
  };

  Color get color => switch (this) {
    TaskPriority.high => const Color(0xFFD65353),
    TaskPriority.medium => const Color(0xFFD18A24),
    TaskPriority.low => const Color(0xFF468B71),
  };
}

extension TaskCategoryLabel on TaskCategory {
  String get label => switch (this) {
    TaskCategory.personal => 'Personal',
    TaskCategory.work => 'Work',
    TaskCategory.study => 'Study',
    TaskCategory.shopping => 'Shopping',
    TaskCategory.health => 'Health',
    TaskCategory.other => 'Other',
  };
}

@immutable
class SubtaskItem {
  const SubtaskItem({
    required this.id,
    required this.title,
    required this.createdAt,
    this.isCompleted = false,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final bool isCompleted;

  SubtaskItem copyWith({String? title, bool? isCompleted}) => SubtaskItem(
    id: id,
    title: title ?? this.title,
    createdAt: createdAt,
    isCompleted: isCompleted ?? this.isCompleted,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'isCompleted': isCompleted,
  };

  factory SubtaskItem.fromJson(Map<String, dynamic> json) => SubtaskItem(
    id: json['id'] as String,
    title: json['title'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    isCompleted: json['isCompleted'] as bool? ?? false,
  );
}

@immutable
class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.priority,
    required this.createdAt,
    required this.dueAt,
    required this.isCompleted,
    this.isInProgress = false,
    this.colorValue,
    this.completedAt,
    this.reminderAt,
    this.recurrence = TaskRecurrence.none,
    this.recurrenceWeekdays = const [],
    this.recurrenceEndDate,
    this.recurrenceAnchorDay,
    this.recurrenceSeriesId,
    this.reminderOffsetMinutes,
    this.subtasks = const [],
    this.tags = const [],
  });

  final String id;
  final String title;
  final String description;
  final TaskCategory category;
  final TaskPriority priority;
  final DateTime createdAt;
  final DateTime? dueAt;
  final bool isCompleted;
  final bool isInProgress;
  final int? colorValue;
  final DateTime? completedAt;
  final DateTime? reminderAt;
  final TaskRecurrence recurrence;
  final List<int> recurrenceWeekdays;
  final DateTime? recurrenceEndDate;
  final int? recurrenceAnchorDay;
  final String? recurrenceSeriesId;
  final int? reminderOffsetMinutes;
  final List<SubtaskItem> subtasks;
  final List<String> tags;

  int get completedSubtaskCount =>
      subtasks.where((subtask) => subtask.isCompleted).length;
  double get subtaskProgress =>
      subtasks.isEmpty ? 0 : completedSubtaskCount / subtasks.length;

  TaskItem copyWith({
    String? title,
    String? description,
    TaskCategory? category,
    TaskPriority? priority,
    DateTime? dueAt,
    bool clearDueDate = false,
    bool? isCompleted,
    bool? isInProgress,
    int? colorValue,
    bool clearColorValue = false,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? reminderAt,
    bool clearReminder = false,
    bool clearReminderOffset = false,
    TaskRecurrence? recurrence,
    List<int>? recurrenceWeekdays,
    DateTime? recurrenceEndDate,
    bool clearRecurrenceEndDate = false,
    int? recurrenceAnchorDay,
    bool clearRecurrenceAnchorDay = false,
    String? recurrenceSeriesId,
    bool clearRecurrenceSeries = false,
    int? reminderOffsetMinutes,
    List<SubtaskItem>? subtasks,
    List<String>? tags,
  }) => TaskItem(
    id: id,
    title: title ?? this.title,
    description: description ?? this.description,
    category: category ?? this.category,
    priority: priority ?? this.priority,
    createdAt: createdAt,
    dueAt: clearDueDate ? null : dueAt ?? this.dueAt,
    isCompleted: isCompleted ?? this.isCompleted,
    isInProgress: isCompleted == true
        ? false
        : isInProgress ?? this.isInProgress,
    colorValue: clearColorValue ? null : colorValue ?? this.colorValue,
    completedAt: clearCompletedAt ? null : completedAt ?? this.completedAt,
    reminderAt: clearReminder ? null : reminderAt ?? this.reminderAt,
    recurrence: recurrence ?? this.recurrence,
    recurrenceWeekdays: recurrenceWeekdays ?? this.recurrenceWeekdays,
    recurrenceEndDate: clearRecurrenceEndDate
        ? null
        : recurrenceEndDate ?? this.recurrenceEndDate,
    recurrenceAnchorDay: clearRecurrenceAnchorDay
        ? null
        : recurrenceAnchorDay ?? this.recurrenceAnchorDay,
    recurrenceSeriesId: clearRecurrenceSeries
        ? null
        : recurrenceSeriesId ?? this.recurrenceSeriesId,
    reminderOffsetMinutes: clearReminderOffset
        ? null
        : reminderOffsetMinutes ?? this.reminderOffsetMinutes,
    subtasks: subtasks ?? this.subtasks,
    tags: List.unmodifiable(tags ?? this.tags),
  );

  bool get isOverdue =>
      !isCompleted && dueAt != null && dueAt!.isBefore(DateTime.now());
  TaskWorkflowStatus get status => isCompleted
      ? TaskWorkflowStatus.completed
      : isInProgress
      ? TaskWorkflowStatus.inProgress
      : TaskWorkflowStatus.pending;

  bool isDueOn(DateTime date) =>
      dueAt != null &&
      dueAt!.year == date.year &&
      dueAt!.month == date.month &&
      dueAt!.day == date.day;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category.name,
    'priority': priority.name,
    'createdAt': createdAt.toIso8601String(),
    'dueAt': dueAt?.toIso8601String(),
    'isCompleted': isCompleted,
    'isInProgress': isInProgress,
    'colorValue': colorValue,
    'completedAt': completedAt?.toIso8601String(),
    'reminderAt': reminderAt?.toIso8601String(),
    'recurrence': recurrence.name,
    'recurrenceWeekdays': recurrenceWeekdays,
    'recurrenceEndDate': recurrenceEndDate?.toIso8601String(),
    'recurrenceAnchorDay': recurrenceAnchorDay,
    'recurrenceSeriesId': recurrenceSeriesId,
    'reminderOffsetMinutes': reminderOffsetMinutes,
    'subtasks': subtasks.map((subtask) => subtask.toJson()).toList(),
    'tags': tags,
  };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
    id: json['id'] as String,
    title: json['title'] as String,
    description: json['description'] as String? ?? '',
    category: TaskCategory.values.firstWhere(
      (item) => item.name == json['category'],
      orElse: () => TaskCategory.other,
    ),
    priority: TaskPriority.values.firstWhere(
      (item) => item.name == json['priority'],
      orElse: () => TaskPriority.medium,
    ),
    createdAt: DateTime.parse(json['createdAt'] as String),
    dueAt: json['dueAt'] == null
        ? null
        : DateTime.parse(json['dueAt'] as String),
    isCompleted: json['isCompleted'] as bool? ?? false,
    isInProgress: (json['isCompleted'] as bool? ?? false)
        ? false
        : json['isInProgress'] as bool? ?? false,
    colorValue: json['colorValue'] as int?,
    completedAt: json['completedAt'] == null
        ? null
        : DateTime.parse(json['completedAt'] as String),
    reminderAt: json['reminderAt'] == null
        ? null
        : DateTime.parse(json['reminderAt'] as String),
    recurrence: TaskRecurrence.values.firstWhere(
      (item) => item.name == json['recurrence'],
      orElse: () => TaskRecurrence.none,
    ),
    recurrenceWeekdays:
        (json['recurrenceWeekdays'] as List<dynamic>?)
            ?.whereType<num>()
            .map((day) => day.toInt())
            .where((day) => day >= DateTime.monday && day <= DateTime.sunday)
            .toSet()
            .toList() ??
        const [],
    recurrenceEndDate: json['recurrenceEndDate'] == null
        ? null
        : DateTime.parse(json['recurrenceEndDate'] as String),
    recurrenceAnchorDay: json['recurrenceAnchorDay'] as int?,
    recurrenceSeriesId: json['recurrenceSeriesId'] as String?,
    reminderOffsetMinutes: json['reminderOffsetMinutes'] as int?,
    subtasks:
        (json['subtasks'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .map(SubtaskItem.fromJson)
            .toList() ??
        const [],
    tags:
        (json['tags'] as List<dynamic>?)
            ?.whereType<String>()
            .map((tag) => tag.trim())
            .where((tag) => tag.isNotEmpty)
            .toSet()
            .toList() ??
        const [],
  );
}
