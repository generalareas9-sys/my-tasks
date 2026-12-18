import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/main.dart';
import 'package:my_first_app/models/task.dart';
import 'package:my_first_app/screens/analytics_screen.dart';
import 'package:my_first_app/services/focus_controller.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Home header and search stay fixed while task content scrolls', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final reminderService = FakeTaskReminderService();
    final taskController = TaskController(reminderService: reminderService);
    final focusController = FocusController(reminderService: reminderService);
    await taskController.load();
    await focusController.load();
    for (var index = 0; index < 6; index++) {
      await taskController.addTask(
        title: 'Task $index',
        description: '',
        category: TaskCategory.personal,
        priority: TaskPriority.medium,
        dueAt: null,
      );
    }
    addTearDown(taskController.dispose);
    addTearDown(focusController.dispose);

    await tester.pumpWidget(
      MyTasksApp(controller: taskController, focusController: focusController),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    final header = find.byKey(const ValueKey('home-fixed-header'));
    final search = find.byKey(const ValueKey('home-search'));
    final scroll = find.byKey(const PageStorageKey('home-content-scroll'));
    expect(header, findsOneWidget);
    expect(search, findsOneWidget);
    expect(find.text('Your progress'), findsOneWidget);

    final searchTopBefore = tester.getTopLeft(search).dy;
    final progressTopBefore = tester.getTopLeft(find.text('Your progress')).dy;
    await tester.drag(scroll, const Offset(0, -15));
    await tester.pumpAndSettle();

    expect(header, findsOneWidget);
    expect(search, findsOneWidget);
    expect(tester.getTopLeft(search).dy, searchTopBefore);
    expect(
      tester.getTopLeft(find.text('Your progress')).dy,
      lessThan(progressTopBefore),
    );
  });

  testWidgets('Analytics scrolls through categories and focus history', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final reminderService = FakeTaskReminderService();
    final taskController = TaskController(reminderService: reminderService);
    final focusController = FocusController(reminderService: reminderService);
    await taskController.load();
    await focusController.load();
    addTearDown(taskController.dispose);
    addTearDown(focusController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: AnalyticsScreen(
          taskController: taskController,
          focusController: focusController,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scroll = find.byKey(const PageStorageKey('analytics-scroll'));
    expect(find.text('Analytics'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Today'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Today'))
          .selected,
      isTrue,
    );

    final scrollable = find.descendant(
      of: scroll,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    final focusHistory = find.text('Focus history');
    final historyEmptyState = find.text(
      'Completed focus sessions will appear here.',
    );
    expect(focusHistory, findsOneWidget);
    final historyRect = tester.getRect(historyEmptyState);
    final viewport = tester.getRect(scroll);
    expect(historyRect.top, greaterThanOrEqualTo(viewport.top));
    expect(historyRect.bottom, lessThanOrEqualTo(viewport.bottom));

    final categoryEmptyState = find.text(
      'Category statistics will appear after tasks are created.',
    );
    var categoryFullyVisible = false;
    for (var step = 1; step <= 10; step++) {
      position.jumpTo(position.maxScrollExtent * (1 - step / 10));
      await tester.pumpAndSettle();
      if (categoryEmptyState.evaluate().isEmpty) continue;
      final categoryRect = tester.getRect(categoryEmptyState);
      final scrollRect = tester.getRect(scroll);
      categoryFullyVisible =
          categoryRect.top >= scrollRect.top &&
          categoryRect.bottom <= scrollRect.bottom;
      if (categoryFullyVisible) break;
    }
    expect(categoryFullyVisible, isTrue);
  });
}
