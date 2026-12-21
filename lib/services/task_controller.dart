import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';
import '../models/section_appearance.dart';
import 'recurrence_scheduler.dart';
import 'task_reminder_service.dart';

class TaskController extends ChangeNotifier {
  TaskController({this._preferences, TaskReminderService? reminderService})
    : _reminderService = reminderService ?? LocalTaskReminderService();

  static const _tasksKey = 'my_tasks_items_v1';
  static const _themeKey = 'my_tasks_theme_v1';
  static const _notificationsKey = 'my_tasks_notifications_enabled_v1';
  static const _sectionBackgroundsKey = 'my_tasks_section_backgrounds_v1';
  SharedPreferences? _preferences;
  final TaskReminderService _reminderService;
  final List<TaskItem> _tasks = [];
  final Map<AppSection, SectionBackgroundStyle> _sectionBackgrounds = {
    AppSection.home: SectionBackgroundStyle.gradient,
    AppSection.tasks: SectionBackgroundStyle.solid,
    AppSection.notes: SectionBackgroundStyle.pattern,
    AppSection.calendar: SectionBackgroundStyle.solid,
  };
  ThemeMode _themeMode = ThemeMode.dark;
  bool _notificationsEnabled = false;
  bool _notificationsAllowed = false;
  bool _isLoaded = false;

  List<TaskItem> get tasks => List.unmodifiable(_tasks);
  ThemeMode get themeMode => _themeMode;
  bool get isLoaded => _isLoaded;
  Map<AppSection, SectionBackgroundStyle> get sectionBackgrounds =>
      Map.unmodifiable(_sectionBackgrounds);
  SectionBackgroundStyle backgroundFor(AppSection section) =>
      _sectionBackgrounds[section] ?? SectionBackgroundStyle.solid;
  bool get notificationsEnabled => _notificationsEnabled;
  bool get notificationsAllowed => _notificationsAllowed;
  TaskReminderService get reminderService => _reminderService;
  List<TaskItem> get upcomingReminders {
    final now = DateTime.now();
    final reminders =
        _tasks
            .where(
              (task) =>
                  !task.isCompleted &&
                  task.reminderAt != null &&
                  task.reminderAt!.isAfter(now),
            )
            .toList()
          ..sort((a, b) => a.reminderAt!.compareTo(b.reminderAt!));
    return List.unmodifiable(reminders);
  }

  int get completedCount => _tasks.where((task) => task.isCompleted).length;
  int get pendingCount =>
      _tasks.where((task) => !task.isCompleted && !task.isInProgress).length;
  int get inProgressCount =>
      _tasks.where((task) => !task.isCompleted && task.isInProgress).length;
  int get overdueCount => _tasks.where((task) => task.isOverdue).length;
  int get todayCount => _tasks
      .where((task) => !task.isCompleted && task.isDueOn(DateTime.now()))
      .length;
  double get todayProgress {
    final todayTasks = _tasks.where((task) => task.isDueOn(DateTime.now()));
    final total = todayTasks.length;
    if (total == 0) return 0;
    return todayTasks.where((task) => task.isCompleted).length / total;
  }

  Future<void> load() async {
    _preferences ??= await SharedPreferences.getInstance();
    final rawTasks = _preferences!.getString(_tasksKey);
    if (rawTasks != null) {
      final decoded = jsonDecode(rawTasks) as List<dynamic>;
      _tasks
        ..clear()
        ..addAll(
          decoded.map(
            (item) => TaskItem.fromJson(item as Map<String, dynamic>),
          ),
        );
    }
    _themeMode = switch (_preferences!.getString(_themeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    _notificationsEnabled = _preferences!.getBool(_notificationsKey) ?? false;
    _loadSectionBackgrounds(_preferences!.getString(_sectionBackgroundsKey));
    await _reminderService.initialize();
    _notificationsAllowed = await _reminderService.notificationsAllowed();
    _isLoaded = true;
    notifyListeners();
    await _synchronizeReminders();
  }

  Future<void> reloadAfterBackupRestore() async {
    for (final task in _tasks) {
      await _reminderService.cancel(task.id);
    }
    _tasks.clear();
    final preferences = _preferences ??= await SharedPreferences.getInstance();
    final rawTasks = preferences.getString(_tasksKey);
    if (rawTasks != null) {
      final decoded = jsonDecode(rawTasks) as List<dynamic>;
      _tasks.addAll(
        decoded.map((item) => TaskItem.fromJson(item as Map<String, dynamic>)),
      );
    }
    _themeMode = switch (preferences.getString(_themeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    _notificationsEnabled = preferences.getBool(_notificationsKey) ?? false;
    _loadSectionBackgrounds(preferences.getString(_sectionBackgroundsKey));
    await _reminderService.refreshLocalTimeZone();
    _notificationsAllowed = await _reminderService.notificationsAllowed();
    notifyListeners();
    await _synchronizeReminders();
  }

  Future<void> addTask({
    required String title,
    required String description,
    required TaskCategory category,
    required TaskPriority priority,
    required DateTime? dueAt,
    bool isInProgress = false,
    int? colorValue,
    DateTime? reminderAt,
    TaskRecurrence recurrence = TaskRecurrence.none,
    List<int> recurrenceWeekdays = const [],
    DateTime? recurrenceEndDate,
    List<SubtaskItem> subtasks = const [],
    List<String> tags = const [],
  }) async {
    final now = DateTime.now();
    final id = now.microsecondsSinceEpoch.toString();
    _tasks.add(
      TaskItem(
        id: id,
        title: title.trim(),
        description: description.trim(),
        category: category,
        priority: priority,
        createdAt: now,
        dueAt: dueAt,
        isCompleted: false,
        isInProgress: isInProgress,
        colorValue: colorValue,
        reminderAt: reminderAt,
        recurrence: recurrence,
        recurrenceWeekdays: List.unmodifiable(recurrenceWeekdays),
        recurrenceEndDate: recurrenceEndDate,
        recurrenceAnchorDay: recurrence == TaskRecurrence.none
            ? null
            : dueAt?.day,
        recurrenceSeriesId: recurrence == TaskRecurrence.none ? null : id,
        reminderOffsetMinutes: _reminderOffset(dueAt, reminderAt),
        subtasks: List.unmodifiable(subtasks),
        tags: List.unmodifiable(tags),
      ),
    );
    await _saveTasks();
    await _synchronizeTaskReminder(_tasks.last);
  }

  Future<void> updateTask(TaskItem updated) async {
    final index = _tasks.indexWhere((task) => task.id == updated.id);
    if (index < 0) return;
    final previous = _tasks[index];
    final recurrence = updated.recurrence;
    final dueDateChanged = updated.dueAt != previous.dueAt;
    final normalized = updated.copyWith(
      recurrenceAnchorDay: recurrence == TaskRecurrence.none
          ? null
          : dueDateChanged
          ? updated.dueAt?.day
          : updated.recurrenceAnchorDay ?? updated.dueAt?.day,
      clearRecurrenceAnchorDay: recurrence == TaskRecurrence.none,
      recurrenceSeriesId: recurrence == TaskRecurrence.none
          ? null
          : updated.recurrenceSeriesId ?? updated.id,
      clearRecurrenceSeries: recurrence == TaskRecurrence.none,
      recurrenceWeekdays: recurrence == TaskRecurrence.none
          ? const []
          : updated.recurrenceWeekdays,
      clearRecurrenceEndDate: recurrence == TaskRecurrence.none,
      clearReminderOffset: true,
      reminderOffsetMinutes: _reminderOffset(updated.dueAt, updated.reminderAt),
      subtasks: List.unmodifiable(updated.subtasks),
      tags: List.unmodifiable(updated.tags),
    );
    _tasks[index] = normalized;
    await _saveTasks();
    await _synchronizeTaskReminder(normalized);
  }

  Future<void> setTaskInProgress(String taskId, bool inProgress) async {
    final index = _tasks.indexWhere((task) => task.id == taskId);
    if (index < 0 || _tasks[index].isCompleted) return;
    _tasks[index] = _tasks[index].copyWith(isInProgress: inProgress);
    await _saveTasks();
  }

  Future<void> toggleTask(TaskItem task) async {
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index < 0) return;
    final current = _tasks[index];
    final completing = !current.isCompleted;
    final completedTask = current.copyWith(
      isCompleted: completing,
      isInProgress: false,
      completedAt: completing ? DateTime.now() : null,
      clearCompletedAt: !completing,
    );
    _tasks[index] = completedTask;

    TaskItem? nextOccurrence;
    if (completing && current.recurrence != TaskRecurrence.none) {
      nextOccurrence = _createNextOccurrence(current);
      if (nextOccurrence != null &&
          !_tasks.any((item) => item.id == nextOccurrence!.id)) {
        _tasks.add(nextOccurrence);
      } else {
        nextOccurrence = null;
      }
    }

    await _saveTasks();
    await _synchronizeTaskReminder(completedTask);
    if (nextOccurrence != null) {
      await _synchronizeTaskReminder(nextOccurrence);
    }
  }

  Future<void> deleteTask(TaskItem task) async {
    _tasks.removeWhere((item) => item.id == task.id);
    await _saveTasks();
    await _reminderService.cancel(task.id);
  }

  Future<void> updateSubtasks(String taskId, List<SubtaskItem> subtasks) async {
    final index = _tasks.indexWhere((task) => task.id == taskId);
    if (index < 0) return;
    _tasks[index] = _tasks[index].copyWith(
      subtasks: List.unmodifiable(subtasks),
    );
    await _saveTasks();
  }

  Future<bool> setNotificationsEnabled(bool enabled) async {
    if (enabled) {
      _notificationsAllowed = await _reminderService.requestPermission();
      if (!_notificationsAllowed) {
        _notificationsEnabled = false;
        notifyListeners();
        return false;
      }
    }
    _notificationsEnabled = enabled;
    await (_preferences ??= await SharedPreferences.getInstance()).setBool(
      _notificationsKey,
      enabled,
    );
    if (enabled) {
      await _synchronizeReminders();
    } else {
      await _cancelTaskReminders();
    }
    notifyListeners();
    return true;
  }

  Future<bool> requestNotificationPermission() async {
    _notificationsAllowed = await _reminderService.requestPermission();
    notifyListeners();
    return _notificationsAllowed;
  }

  Future<void> openNotificationSettings() =>
      _reminderService.openNotificationSettings();

  Future<void> refreshReminderState() async {
    await _reminderService.refreshLocalTimeZone();
    _notificationsAllowed = await _reminderService.notificationsAllowed();
    await _synchronizeReminders();
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await (_preferences ??= await SharedPreferences.getInstance()).setString(
      _themeKey,
      value,
    );
  }

  Future<void> setSectionBackground(
    AppSection section,
    SectionBackgroundStyle style,
  ) async {
    final previous = _sectionBackgrounds[section];
    _sectionBackgrounds[section] = style;
    final encoded = jsonEncode({
      for (final entry in _sectionBackgrounds.entries)
        entry.key.name: entry.value.name,
    });
    try {
      final saved =
          await (_preferences ??= await SharedPreferences.getInstance())
              .setString(_sectionBackgroundsKey, encoded);
      if (!saved) throw StateError('Could not save section appearance.');
      notifyListeners();
    } catch (_) {
      if (previous != null) _sectionBackgrounds[section] = previous;
      rethrow;
    }
  }

  void _loadSectionBackgrounds(String? raw) {
    _sectionBackgrounds
      ..clear()
      ..addAll({
        AppSection.home: SectionBackgroundStyle.gradient,
        AppSection.tasks: SectionBackgroundStyle.solid,
        AppSection.notes: SectionBackgroundStyle.pattern,
        AppSection.calendar: SectionBackgroundStyle.solid,
      });
    if (raw == null) return;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Saved section backgrounds are invalid.');
    }
    for (final entry in decoded.entries) {
      final section = AppSection.values.where(
        (value) => value.name == entry.key,
      );
      final style = SectionBackgroundStyle.values.where(
        (value) => value.name == entry.value,
      );
      if (section.isEmpty || style.isEmpty) {
        throw const FormatException('A saved section background is invalid.');
      }
      _sectionBackgrounds[section.single] = style.single;
    }
  }

  Future<void> _saveTasks() async {
    notifyListeners();
    await (_preferences ??= await SharedPreferences.getInstance()).setString(
      _tasksKey,
      jsonEncode(_tasks.map((task) => task.toJson()).toList()),
    );
  }

  Future<void> _synchronizeReminders() async {
    if (!_notificationsEnabled || !_notificationsAllowed) {
      await _cancelTaskReminders();
      return;
    }
    for (final task in _tasks) {
      await _synchronizeTaskReminder(task);
    }
  }

  Future<void> _cancelTaskReminders() async {
    for (final task in _tasks) {
      await _reminderService.cancel(task.id);
    }
  }

  Future<void> _synchronizeTaskReminder(TaskItem task) async {
    final reminderAt = task.reminderAt;
    if (!_notificationsEnabled ||
        !_notificationsAllowed ||
        task.isCompleted ||
        reminderAt == null ||
        !reminderAt.isAfter(DateTime.now())) {
      await _reminderService.cancel(task.id);
      return;
    }
    await _reminderService.schedule(task);
  }

  TaskItem? _createNextOccurrence(TaskItem task) {
    final dueAt = task.dueAt;
    final seriesId = task.recurrenceSeriesId ?? task.id;
    if (dueAt == null) return null;
    final reminderOffset = task.reminderOffsetMinutes;
    final searchAfter = reminderOffset != null && reminderOffset > 0
        ? DateTime.now().add(Duration(minutes: reminderOffset))
        : DateTime.now();
    final nextDueAt = RecurrenceScheduler.nextDueAt(task, after: searchAfter);
    if (nextDueAt == null) return null;
    final id = '$seriesId@${nextDueAt.toIso8601String()}';
    final nextReminderAt = reminderOffset == null
        ? null
        : nextDueAt.subtract(Duration(minutes: reminderOffset));
    final subtaskCreatedAt = DateTime.now();
    return TaskItem(
      id: id,
      title: task.title,
      description: task.description,
      category: task.category,
      priority: task.priority,
      createdAt: DateTime.now(),
      dueAt: nextDueAt,
      isCompleted: false,
      colorValue: task.colorValue,
      reminderAt: nextReminderAt,
      recurrence: task.recurrence,
      recurrenceWeekdays: task.recurrenceWeekdays,
      recurrenceEndDate: task.recurrenceEndDate,
      recurrenceAnchorDay: task.recurrenceAnchorDay ?? dueAt.day,
      recurrenceSeriesId: seriesId,
      reminderOffsetMinutes: reminderOffset,
      subtasks: List.unmodifiable([
        for (var index = 0; index < task.subtasks.length; index++)
          SubtaskItem(
            id: '${id}_subtask_${index + 1}',
            title: task.subtasks[index].title,
            createdAt: subtaskCreatedAt,
          ),
      ]),
      tags: List.unmodifiable(task.tags),
    );
  }

  int? _reminderOffset(DateTime? dueAt, DateTime? reminderAt) {
    if (dueAt == null || reminderAt == null) return null;
    return dueAt.difference(reminderAt).inMinutes;
  }
}
