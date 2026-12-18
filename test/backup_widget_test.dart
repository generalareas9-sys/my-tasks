import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_first_app/main.dart';
import 'package:my_first_app/services/focus_controller.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Settings opens the backup and restore screen', (tester) async {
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
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Backup & restore'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Backup & restore'));
    await tester.pumpAndSettle();

    expect(find.text('Keep your data safe'), findsOneWidget);
    expect(find.text('Create Backup'), findsOneWidget);
    expect(find.text('Restore from file'), findsOneWidget);
  });
}
