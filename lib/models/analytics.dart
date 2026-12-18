import 'package:material_ui/material_ui.dart';

import 'task.dart';

enum AnalyticsRange { today, week, month, custom }

@immutable
class CategoryAnalytics {
  const CategoryAnalytics({
    required this.category,
    required this.total,
    required this.completed,
  });

  final TaskCategory category;
  final int total;
  final int completed;
  int get pending => total - completed;
  double get completionRate => total == 0 ? 0 : completed / total;
}

@immutable
class DailyAnalytics {
  const DailyAnalytics({
    required this.date,
    required this.createdTasks,
    required this.completedTasks,
    required this.focusMinutes,
  });

  final DateTime date;
  final int createdTasks;
  final int completedTasks;
  final int focusMinutes;
  double get completionRate =>
      createdTasks == 0 ? 0 : completedTasks / createdTasks;
}
