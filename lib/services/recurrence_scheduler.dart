import '../models/task.dart';

class RecurrenceScheduler {
  const RecurrenceScheduler._();

  static DateTime? nextDueAt(TaskItem task, {required DateTime after}) {
    final dueAt = task.dueAt;
    if (dueAt == null || task.recurrence == TaskRecurrence.none) return null;

    DateTime? candidate;
    switch (task.recurrence) {
      case TaskRecurrence.none:
        return null;
      case TaskRecurrence.daily:
        final calendarDays = _calendarDay(after) - _calendarDay(dueAt);
        var days = calendarDays < 1 ? 1 : calendarDays;
        var next = _dayOffset(dueAt, days);
        while (!next.isAfter(after)) {
          days++;
          next = _dayOffset(dueAt, days);
        }
        candidate = next;
        break;
      case TaskRecurrence.weekly:
        var next = _dayOffset(dueAt, 7);
        while (!next.isAfter(after)) {
          next = _dayOffset(next, 7);
        }
        candidate = next;
        break;
      case TaskRecurrence.monthly:
        final anchorDay = task.recurrenceAnchorDay ?? dueAt.day;
        var months = 1;
        var next = _monthOffset(dueAt, months, anchorDay);
        while (!next.isAfter(after)) {
          months++;
          next = _monthOffset(dueAt, months, anchorDay);
        }
        candidate = next;
        break;
      case TaskRecurrence.customWeekdays:
        if (task.recurrenceWeekdays.isEmpty) return null;
        final afterDate = _calendarDay(after);
        final dueDate = _calendarDay(dueAt);
        final firstDay = afterDate > dueDate ? afterDate : dueDate;
        for (var offset = firstDay == dueDate ? 1 : 0; offset <= 7; offset++) {
          final day = _dayOffset(dueAt, firstDay - dueDate + offset);
          if (task.recurrenceWeekdays.contains(day.weekday) &&
              day.isAfter(after)) {
            candidate = day;
            break;
          }
        }
        break;
    }

    if (candidate == null ||
        !_isWithinEndDate(candidate, task.recurrenceEndDate)) {
      return null;
    }
    return candidate;
  }

  static int _calendarDay(DateTime date) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(1970)).inDays;

  static DateTime _dayOffset(DateTime date, int days) => DateTime(
    date.year,
    date.month,
    date.day + days,
    date.hour,
    date.minute,
    date.second,
    date.millisecond,
    date.microsecond,
  );

  static DateTime _monthOffset(DateTime date, int months, int anchorDay) {
    final firstOfMonth = DateTime(date.year, date.month + months, 1);
    final lastDay = DateTime(firstOfMonth.year, firstOfMonth.month + 1, 0).day;
    return DateTime(
      firstOfMonth.year,
      firstOfMonth.month,
      anchorDay > lastDay ? lastDay : anchorDay,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
    );
  }

  static bool _isWithinEndDate(DateTime candidate, DateTime? endDate) {
    if (endDate == null) return true;
    return _calendarDay(candidate) <= _calendarDay(endDate);
  }
}
