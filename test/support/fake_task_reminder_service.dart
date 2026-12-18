import 'package:my_first_app/models/task.dart';
import 'package:my_first_app/services/task_reminder_service.dart';

class FakeTaskReminderService implements TaskReminderService {
  bool allowed = true;
  final Map<String, TaskItem> scheduled = {};
  final List<String> cancelled = [];
  int permissionRequests = 0;
  int timezoneRefreshes = 0;
  int settingsOpened = 0;
  DateTime? focusScheduledAt;
  String? focusNotificationTitle;
  String? focusNotificationBody;
  int focusScheduleCount = 0;
  int focusCancelCount = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> refreshLocalTimeZone() async {
    timezoneRefreshes++;
  }

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowed;
  }

  @override
  Future<bool> notificationsAllowed() async => allowed;

  @override
  Future<void> openNotificationSettings() async {
    settingsOpened++;
  }

  @override
  Future<void> schedule(TaskItem task) async {
    scheduled[task.id] = task;
  }

  @override
  Future<void> cancel(String taskId) async {
    scheduled.remove(taskId);
    cancelled.add(taskId);
  }

  @override
  Future<void> scheduleFocusCompletion({
    required DateTime scheduledAt,
    required String title,
    required String body,
  }) async {
    focusScheduledAt = scheduledAt;
    focusNotificationTitle = title;
    focusNotificationBody = body;
    focusScheduleCount++;
  }

  @override
  Future<void> cancelFocusCompletion() async {
    focusScheduledAt = null;
    focusCancelCount++;
  }
}
