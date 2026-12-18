import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/focus_session.dart';
import 'package:my_first_app/services/focus_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

class _MutableClock {
  _MutableClock(this.now);

  DateTime now;

  DateTime call() => now;

  void advance(Duration duration) {
    now = now.add(duration);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'pause, resume, background refresh and restart retain the deadline',
    () async {
      final clock = _MutableClock(DateTime(2026, 12, 18, 9));
      final reminders = FakeTaskReminderService();
      final controller = FocusController(
        reminderService: reminders,
        clock: clock.call,
      );
      await controller.load();
      await controller.updateDurations(
        focusMinutes: 1,
        shortBreakMinutes: 5,
        longBreakMinutes: 15,
      );
      await controller.selectTask(taskId: 'task-1', taskTitle: 'Read chapter');
      await controller.start();

      expect(controller.isRunning, isTrue);
      expect(controller.endAt, clock.now.add(const Duration(seconds: 60)));
      expect(reminders.focusScheduledAt, controller.endAt);
      expect(reminders.focusNotificationTitle, 'Focus session complete');

      clock.advance(const Duration(seconds: 20));
      await controller.refresh();
      expect(controller.remainingSeconds, 40);
      await controller.pause();
      expect(controller.isRunning, isFalse);
      expect(controller.remainingSeconds, 40);

      clock.advance(const Duration(seconds: 30));
      await controller.refresh();
      expect(controller.remainingSeconds, 40);

      await controller.resume();
      expect(controller.endAt, clock.now.add(const Duration(seconds: 40)));
      clock.advance(const Duration(seconds: 15));
      await controller.refresh();
      expect(controller.remainingSeconds, 25);
      controller.dispose();

      final restored = FocusController(
        reminderService: reminders,
        clock: clock.call,
      );
      await restored.load();
      expect(restored.isRunning, isTrue);
      expect(restored.remainingSeconds, 25);
      expect(restored.selectedTaskTitle, 'Read chapter');
      final completionAt = restored.endAt;

      clock.advance(const Duration(seconds: 25));
      await restored.refresh();
      expect(restored.isRunning, isFalse);
      expect(restored.mode, FocusMode.shortBreak);
      expect(restored.completedSessions, 1);
      expect(restored.totalFocusMinutes, 1);
      expect(restored.history.single.status, FocusSessionStatus.completed);
      expect(restored.history.single.taskId, 'task-1');
      expect(restored.history.single.taskTitle, 'Read chapter');
      expect(restored.taskStatistics.single.sessions, 1);
      expect(restored.taskStatistics.single.minutes, 1);
      expect(reminders.focusScheduledAt, completionAt);
      restored.dispose();

      final reopened = FocusController(
        reminderService: reminders,
        clock: clock.call,
      );
      await reopened.load();
      expect(reopened.completedSessions, 1);
      expect(reopened.mode, FocusMode.shortBreak);
      reopened.dispose();
    },
  );

  test('every fourth completed focus session selects a long break', () async {
    final clock = _MutableClock(DateTime(2026, 12, 18, 9));
    final reminders = FakeTaskReminderService();
    final controller = FocusController(
      reminderService: reminders,
      clock: clock.call,
    );
    await controller.load();
    await controller.updateDurations(
      focusMinutes: 1,
      shortBreakMinutes: 1,
      longBreakMinutes: 1,
    );

    for (var session = 1; session <= 4; session++) {
      expect(controller.mode, FocusMode.focus);
      await controller.start();
      clock.advance(const Duration(minutes: 1));
      await controller.refresh();
      expect(
        controller.mode,
        session == 4 ? FocusMode.longBreak : FocusMode.shortBreak,
      );
      if (session < 4) {
        await controller.skip();
      }
    }

    expect(controller.completedSessions, 4);
    expect(controller.completedInCycle, 0);
    await controller.start();
    expect(reminders.focusNotificationTitle, 'Break is over');
    clock.advance(const Duration(minutes: 1));
    await controller.refresh();
    expect(controller.mode, FocusMode.focus);
    controller.dispose();
  });

  test(
    'skipped and reset focus sessions are recorded but not counted as complete',
    () async {
      final clock = _MutableClock(DateTime(2026, 12, 18, 9));
      final controller = FocusController(
        reminderService: FakeTaskReminderService(),
        clock: clock.call,
      );
      await controller.load();
      await controller.updateDurations(
        focusMinutes: 1,
        shortBreakMinutes: 1,
        longBreakMinutes: 1,
      );
      await controller.start();
      clock.advance(const Duration(seconds: 10));
      await controller.skip();
      expect(controller.history.single.status, FocusSessionStatus.skipped);
      expect(controller.completedSessions, 0);

      await controller.skip();
      await controller.start();
      clock.advance(const Duration(seconds: 20));
      await controller.reset();
      expect(controller.history.first.status, FocusSessionStatus.interrupted);
      expect(controller.completedSessions, 0);
      expect(controller.mode, FocusMode.focus);
      expect(controller.remainingSeconds, 60);
      controller.dispose();
    },
  );

  test('custom durations persist and invalid durations are rejected', () async {
    final reminders = FakeTaskReminderService();
    final controller = FocusController(reminderService: reminders);
    await controller.load();
    await controller.updateDurations(
      focusMinutes: 45,
      shortBreakMinutes: 8,
      longBreakMinutes: 20,
    );
    controller.dispose();

    final restored = FocusController(reminderService: reminders);
    await restored.load();
    expect(restored.focusMinutes, 45);
    expect(restored.shortBreakMinutes, 8);
    expect(restored.longBreakMinutes, 20);
    await expectLater(
      restored.updateDurations(
        focusMinutes: 0,
        shortBreakMinutes: 5,
        longBreakMinutes: 15,
      ),
      throwsRangeError,
    );
    restored.dispose();
  });

  test('completion alerts follow notification permission changes', () async {
    final reminders = FakeTaskReminderService()..allowed = false;
    final controller = FocusController(reminderService: reminders);
    await controller.load();
    await controller.updateDurations(
      focusMinutes: 1,
      shortBreakMinutes: 1,
      longBreakMinutes: 1,
    );
    await controller.start();
    expect(reminders.focusScheduleCount, 0);

    reminders.allowed = true;
    await controller.refresh();
    expect(reminders.focusScheduleCount, 1);
    expect(reminders.focusScheduledAt, isNotNull);

    await controller.pause();
    expect(reminders.focusScheduledAt, isNull);
    controller.dispose();
  });
}
