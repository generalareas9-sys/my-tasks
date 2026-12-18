import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/analytics.dart';
import 'package:my_first_app/models/focus_session.dart';
import 'package:my_first_app/models/task.dart';
import 'package:my_first_app/services/analytics_service.dart';

void main() {
  final now = DateTime(2026, 12, 18, 14, 30);
  final service = AnalyticsService(clock: () => now);

  test('empty analytics produce safe zero values', () {
    final analytics = service.calculate(
      tasks: const [],
      focusHistory: const [],
      range: AnalyticsRange.today,
    );

    expect(analytics.totalTasks, 0);
    expect(analytics.completedTasks, 0);
    expect(analytics.overallCompletionRate, 0);
    expect(analytics.completedFocusSessions, 0);
    expect(analytics.averageFocusMinutes, 0);
    expect(analytics.categories, isEmpty);
  });

  test('daily and category analytics use stored task timestamps', () {
    final tasks = [
      TaskItem(
        id: 'work',
        title: 'Review',
        description: '',
        category: TaskCategory.work,
        priority: TaskPriority.high,
        createdAt: now.subtract(const Duration(hours: 2)),
        dueAt: now,
        isCompleted: true,
        completedAt: now.subtract(const Duration(hours: 1)),
      ),
      TaskItem(
        id: 'study',
        title: 'Read',
        description: '',
        category: TaskCategory.study,
        priority: TaskPriority.medium,
        createdAt: now,
        dueAt: now,
        isCompleted: false,
      ),
    ];
    final analytics = service.calculate(
      tasks: tasks,
      focusHistory: const [],
      range: AnalyticsRange.today,
    );

    expect(analytics.totalTasks, 2);
    expect(analytics.completedTasks, 1);
    expect(analytics.pendingTasks, 1);
    expect(analytics.createdInRange, 2);
    expect(analytics.completedInRange, 1);
    expect(analytics.rangeCompletionRate, 0.5);
    expect(
      analytics.categories
          .singleWhere((item) => item.category == TaskCategory.work)
          .completionRate,
      1,
    );
  });

  test('weekly and monthly analytics respect date boundaries', () {
    final thisWeek = now.subtract(const Duration(days: 2));
    final lastMonth = DateTime(now.year, now.month - 1, 20);
    final tasks = [
      TaskItem(
        id: 'week',
        title: 'Weekly',
        description: '',
        category: TaskCategory.personal,
        priority: TaskPriority.low,
        createdAt: thisWeek,
        dueAt: thisWeek,
        isCompleted: true,
        completedAt: thisWeek,
      ),
      TaskItem(
        id: 'month',
        title: 'Pending',
        description: '',
        category: TaskCategory.other,
        priority: TaskPriority.low,
        createdAt: now,
        dueAt: now,
        isCompleted: false,
      ),
      TaskItem(
        id: 'last-month',
        title: 'Old',
        description: '',
        category: TaskCategory.personal,
        priority: TaskPriority.low,
        createdAt: lastMonth,
        dueAt: lastMonth,
        isCompleted: true,
        completedAt: lastMonth,
      ),
    ];

    final week = service.calculate(
      tasks: tasks,
      focusHistory: const [],
      range: AnalyticsRange.week,
    );
    expect(week.weeklyCompletedTasks, 1);

    final month = service.calculate(
      tasks: tasks,
      focusHistory: const [],
      range: AnalyticsRange.month,
    );
    expect(month.monthlyCompletedTasks, 1);
    expect(month.monthlyPendingTasks, 1);
  });

  test('focus analytics exclude skipped and interrupted sessions', () {
    final history = [
      FocusHistoryEntry(
        id: 'done-1',
        startedAt: now.subtract(const Duration(minutes: 25)),
        endedAt: now,
        durationSeconds: 25 * 60,
        status: FocusSessionStatus.completed,
      ),
      FocusHistoryEntry(
        id: 'done-2',
        startedAt: now.subtract(const Duration(hours: 26)),
        endedAt: now.subtract(const Duration(hours: 25)),
        durationSeconds: 30 * 60,
        status: FocusSessionStatus.completed,
      ),
      FocusHistoryEntry(
        id: 'skipped',
        startedAt: now.subtract(const Duration(minutes: 5)),
        endedAt: now,
        durationSeconds: 999,
        status: FocusSessionStatus.skipped,
      ),
    ];
    final invalidHistory = history.map((entry) {
      if (entry.id == 'skipped') {
        return FocusHistoryEntry(
          id: entry.id,
          startedAt: now.subtract(const Duration(minutes: 5)),
          endedAt: now,
          durationSeconds: entry.durationSeconds,
          status: entry.status,
        );
      }
      return entry;
    }).toList();

    final analytics = service.calculate(
      tasks: const [],
      focusHistory: invalidHistory,
      range: AnalyticsRange.week,
    );
    expect(analytics.completedFocusSessions, 2);
    expect(analytics.totalFocusMinutes, 55);
    expect(analytics.averageFocusMinutes, 27);
    expect(analytics.dailyFocusMinutes, 25);
  });

  test(
    'custom date range and recurring occurrences are counted as records',
    () {
      final start = DateTime(2026, 12, 10);
      final end = DateTime(2026, 12, 12);
      final tasks = [
        TaskItem(
          id: 'one',
          title: 'Original',
          description: '',
          category: TaskCategory.work,
          priority: TaskPriority.medium,
          createdAt: start,
          dueAt: start,
          isCompleted: false,
          recurrence: TaskRecurrence.daily,
        ),
        TaskItem(
          id: 'one@occurrence',
          title: 'Original',
          description: '',
          category: TaskCategory.work,
          priority: TaskPriority.medium,
          createdAt: end,
          dueAt: end,
          isCompleted: true,
          completedAt: end,
          recurrence: TaskRecurrence.daily,
          recurrenceSeriesId: 'one',
        ),
      ];
      final analytics = service.calculate(
        tasks: tasks,
        focusHistory: const [],
        range: AnalyticsRange.custom,
        customStart: start,
        customEnd: end,
      );
      expect(analytics.createdInRange, 2);
      expect(analytics.completedInRange, 1);
    },
  );
}
