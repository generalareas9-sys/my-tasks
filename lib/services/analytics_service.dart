import '../models/analytics.dart';
import '../models/focus_session.dart';
import '../models/task.dart';

class ProductivityAnalytics {
  const ProductivityAnalytics({
    required this.totalTasks,
    required this.completedTasks,
    required this.pendingTasks,
    required this.overdueTasks,
    required this.createdInRange,
    required this.completedInRange,
    required this.pendingInRange,
    required this.completedFocusSessions,
    required this.totalFocusMinutes,
    required this.averageFocusMinutes,
    required this.dailyFocusMinutes,
    required this.weeklyFocusMinutes,
    required this.categories,
    required this.daily,
    required this.mostProductiveDay,
    required this.weeklyCompletedTasks,
    required this.monthlyCompletedTasks,
    required this.monthlyPendingTasks,
  });

  final int totalTasks;
  final int completedTasks;
  final int pendingTasks;
  final int overdueTasks;
  final int createdInRange;
  final int completedInRange;
  final int pendingInRange;
  final int completedFocusSessions;
  final int totalFocusMinutes;
  final int averageFocusMinutes;
  final int dailyFocusMinutes;
  final int weeklyFocusMinutes;
  final List<CategoryAnalytics> categories;
  final List<DailyAnalytics> daily;
  final DateTime? mostProductiveDay;
  final int weeklyCompletedTasks;
  final int monthlyCompletedTasks;
  final int monthlyPendingTasks;

  double get overallCompletionRate =>
      totalTasks == 0 ? 0 : completedTasks / totalTasks;
  double get rangeCompletionRate =>
      createdInRange == 0 ? 0 : completedInRange / createdInRange;
}

class AnalyticsService {
  const AnalyticsService({this.clock});

  final DateTime Function()? clock;

  DateTime get now => (clock ?? DateTime.now)();

  DateTime startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime endOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day, 23, 59, 59, 999);

  bool isInRange(DateTime date, DateTime start, DateTime end) =>
      !date.isBefore(start) && !date.isAfter(end);

  ({DateTime start, DateTime end}) rangeFor(
    AnalyticsRange range,
    DateTime? customStart,
    DateTime? customEnd,
  ) {
    final today = startOfDay(now);
    return switch (range) {
      AnalyticsRange.today => (start: today, end: endOfDay(today)),
      AnalyticsRange.week => (
        start: today.subtract(Duration(days: today.weekday - DateTime.monday)),
        end: endOfDay(today),
      ),
      AnalyticsRange.month => (
        start: DateTime(today.year, today.month),
        end: endOfDay(today),
      ),
      AnalyticsRange.custom => (
        start: startOfDay(customStart ?? today),
        end: endOfDay(customEnd ?? customStart ?? today),
      ),
    };
  }

  ProductivityAnalytics calculate({
    required List<TaskItem> tasks,
    required List<FocusHistoryEntry> focusHistory,
    required AnalyticsRange range,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final bounds = rangeFor(range, customStart, customEnd);
    final rangeTasks = tasks.where((task) {
      return isInRange(task.createdAt, bounds.start, bounds.end);
    }).toList();
    final rangeCompletedTasks = rangeTasks
        .where(
          (task) =>
              task.isCompleted &&
              task.completedAt != null &&
              isInRange(task.completedAt!, bounds.start, bounds.end),
        )
        .length;

    final today = startOfDay(now);
    final weekStart = today.subtract(
      Duration(days: today.weekday - DateTime.monday),
    );
    final dailyCompletedFocus = focusHistory.where((entry) {
      return entry.status == FocusSessionStatus.completed &&
          isInRange(entry.endedAt, today, endOfDay(today));
    }).toList();
    final dailyFocusMinutes =
        dailyCompletedFocus.fold<int>(
          0,
          (total, entry) => total + entry.durationSeconds,
        ) ~/
        60;

    final weeklyFocusMinutes =
        focusHistory
            .where((entry) {
              return entry.status == FocusSessionStatus.completed &&
                  isInRange(entry.endedAt, weekStart, endOfDay(today));
            })
            .fold<int>(0, (total, entry) => total + entry.durationSeconds) ~/
        60;

    final completedFocus = focusHistory
        .where((entry) => entry.status == FocusSessionStatus.completed)
        .toList();
    final totalFocusSeconds = completedFocus.fold<int>(
      0,
      (total, entry) => total + entry.durationSeconds,
    );

    final categories = TaskCategory.values
        .map((category) {
          final categoryTasks = rangeTasks
              .where((task) => task.category == category)
              .toList();
          final completed = categoryTasks
              .where(
                (task) =>
                    task.isCompleted &&
                    task.completedAt != null &&
                    isInRange(task.completedAt!, bounds.start, bounds.end),
              )
              .length;
          return CategoryAnalytics(
            category: category,
            total: categoryTasks.length,
            completed: completed,
          );
        })
        .where((item) => item.total > 0)
        .toList();

    final daily = <DailyAnalytics>[];
    var cursor = bounds.start;
    final lastDay = startOfDay(bounds.end);
    while (!cursor.isAfter(lastDay)) {
      final dayStart = startOfDay(cursor);
      final dayEnd = endOfDay(cursor);
      final created = tasks
          .where((task) => isInRange(task.createdAt, dayStart, dayEnd))
          .length;
      final completed = tasks
          .where(
            (task) =>
                task.isCompleted &&
                task.completedAt != null &&
                isInRange(task.completedAt!, dayStart, dayEnd),
          )
          .length;
      final focusMinutes =
          focusHistory
              .where((entry) {
                return entry.status == FocusSessionStatus.completed &&
                    isInRange(entry.endedAt, dayStart, dayEnd);
              })
              .fold<int>(0, (total, entry) => total + entry.durationSeconds) ~/
          60;
      daily.add(
        DailyAnalytics(
          date: dayStart,
          createdTasks: created,
          completedTasks: completed,
          focusMinutes: focusMinutes,
        ),
      );
      cursor = dayStart.add(const Duration(days: 1));
    }

    final overdueTasks = tasks.where((task) => task.isOverdue).length;
    DailyAnalytics? productiveDay;
    for (final day in daily) {
      if (productiveDay == null ||
          day.completedTasks > productiveDay.completedTasks ||
          (day.completedTasks == productiveDay.completedTasks &&
              day.focusMinutes > productiveDay.focusMinutes)) {
        productiveDay = day;
      }
    }
    if (productiveDay != null &&
        productiveDay.completedTasks == 0 &&
        productiveDay.focusMinutes == 0) {
      productiveDay = null;
    }
    final monthlyStart = DateTime(now.year, now.month);
    final monthlyEnd = endOfDay(today);
    final monthlyTasks = tasks.where((task) {
      return isInRange(task.createdAt, monthlyStart, monthlyEnd);
    }).toList();
    final monthlyCompleted = monthlyTasks
        .where((task) => task.isCompleted)
        .length;
    final weeklyCompleted = tasks.where((task) {
      return task.isCompleted &&
          task.completedAt != null &&
          isInRange(task.completedAt!, weekStart, endOfDay(today));
    }).length;
    return ProductivityAnalytics(
      totalTasks: tasks.length,
      completedTasks: tasks.where((task) => task.isCompleted).length,
      pendingTasks: tasks.where((task) => !task.isCompleted).length,
      overdueTasks: overdueTasks,
      createdInRange: rangeTasks.length,
      completedInRange: rangeCompletedTasks,
      pendingInRange: rangeTasks.length - rangeCompletedTasks,
      completedFocusSessions: completedFocus.length,
      totalFocusMinutes: totalFocusSeconds ~/ 60,
      averageFocusMinutes: completedFocus.isEmpty
          ? 0
          : (totalFocusSeconds ~/ completedFocus.length) ~/ 60,
      dailyFocusMinutes: dailyFocusMinutes,
      weeklyFocusMinutes: weeklyFocusMinutes,
      categories: categories,
      daily: daily,
      mostProductiveDay: productiveDay?.date,
      weeklyCompletedTasks: weeklyCompleted,
      monthlyCompletedTasks: monthlyCompleted,
      monthlyPendingTasks: monthlyTasks.length - monthlyCompleted,
    );
  }
}
