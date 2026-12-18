import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/main.dart';
import 'package:my_first_app/screens/focus_screen.dart';
import 'package:my_first_app/services/focus_controller.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('focus screen opens from Home and controls the timer', (
    tester,
  ) async {
    final reminderService = FakeTaskReminderService();
    final taskController = TaskController(reminderService: reminderService);
    final focusController = FocusController(reminderService: reminderService);
    await taskController.load();
    await focusController.load();
    addTearDown(taskController.dispose);
    addTearDown(focusController.dispose);

    await tester.pumpWidget(
      MyTasksApp(controller: taskController, focusController: focusController),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Focus timer'));
    await tester.pumpAndSettle();
    expect(find.text('Focus'), findsNWidgets(2));
    expect(find.text('25:00'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);

    await tester.tap(find.text('Short break'));
    await tester.pumpAndSettle();
    expect(find.text('05:00'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('focus-start-pause')));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('focus-start-pause')));
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);

    await tester.tap(find.byTooltip('Reset session'));
    await tester.pumpAndSettle();
    expect(focusController.isRunning, isFalse);
    expect(focusController.remainingSeconds, 5 * 60);
  });

  testWidgets('Focus history card clears the system navigation inset', (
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
        home: FocusScreen(
          controller: focusController,
          taskController: taskController,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byKey(const PageStorageKey('focus-screen-scroll'));
    final verticalScrollable = find.descendant(
      of: list,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    final position = tester.state<ScrollableState>(verticalScrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();

    final historyText = find.text(
      'Your completed and interrupted focus sessions will be saved here.',
    );
    final historyCard = find.ancestor(
      of: historyText,
      matching: find.byType(Card),
    );
    final cardRect = tester.getRect(historyCard);
    final viewportRect = tester.getRect(list);
    expect(cardRect.top, greaterThanOrEqualTo(viewportRect.top));
    expect(cardRect.bottom, lessThanOrEqualTo(viewportRect.bottom));
  });
}
