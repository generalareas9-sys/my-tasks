import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/task.dart';

abstract interface class TaskReminderService {
  Future<void> initialize();
  Future<void> refreshLocalTimeZone();
  Future<bool> requestPermission();
  Future<bool> notificationsAllowed();
  Future<void> openNotificationSettings();
  Future<void> schedule(TaskItem task);
  Future<void> cancel(String taskId);
  Future<void> scheduleFocusCompletion({
    required DateTime scheduledAt,
    required String title,
    required String body,
  });
  Future<void> cancelFocusCompletion();
}

class LocalTaskReminderService implements TaskReminderService {
  LocalTaskReminderService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _channelId = 'task_reminders';
  static const _channelName = 'Task reminders';
  static const _focusNotificationId = 0x4D5954;
  static const _focusChannelId = 'focus_sessions';
  static const _focusChannelName = 'Focus sessions';
  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    await refreshLocalTimeZone();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(),
        macOS: DarwinInitializationSettings(),
      ),
    );
    _initialized = true;
  }

  @override
  Future<void> refreshLocalTimeZone() async {
    final timezoneInfo = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
  }

  @override
  Future<bool> requestPermission() async {
    if (!_initialized) await initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.requestPermissions(alert: true, badge: false, sound: true);
    } else if (defaultTargetPlatform == TargetPlatform.macOS) {
      final macos = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      await macos?.requestPermissions(alert: true, badge: false, sound: true);
    }
    return notificationsAllowed();
  }

  @override
  Future<bool> notificationsAllowed() async {
    if (!_initialized) await initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.areNotificationsEnabled() ?? false;
    }
    return true;
  }

  @override
  Future<void> openNotificationSettings() async {
    if (!_initialized) await initialize();
    await _plugin.openAppNotificationSettings();
  }

  @override
  Future<void> schedule(TaskItem task) async {
    if (!_initialized) await initialize();
    final reminderAt = task.reminderAt;
    if (reminderAt == null) return;

    await _plugin.zonedSchedule(
      id: _notificationId(task.id),
      title: task.title,
      body: task.description.isNotEmpty
          ? task.description
          : _dueDescription(task.dueAt),
      payload: task.id,
      scheduledDate: tz.TZDateTime.from(reminderAt, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: 'Notifications for your task reminders.',
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_notification',
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(String taskId) async {
    await _plugin.cancel(id: _notificationId(taskId));
  }

  @override
  Future<void> scheduleFocusCompletion({
    required DateTime scheduledAt,
    required String title,
    required String body,
  }) async {
    if (!_initialized) await initialize();
    await _plugin.zonedSchedule(
      id: _focusNotificationId,
      title: title,
      body: body,
      payload: 'focus',
      scheduledDate: tz.TZDateTime.from(scheduledAt, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _focusChannelId,
          _focusChannelName,
          channelDescription: 'Alerts when a focus session or break ends.',
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_notification',
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancelFocusCompletion() async {
    await _plugin.cancel(id: _focusNotificationId);
  }

  static int _notificationId(String taskId) {
    var hash = 0x811c9dc5;
    for (final codeUnit in taskId.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0x7fffffff;
    }
    return hash == _focusNotificationId ? hash + 1 : hash;
  }

  static String _dueDescription(DateTime? dueAt) {
    if (dueAt == null) return 'Your task reminder is due.';
    final hour = dueAt.hour % 12 == 0 ? 12 : dueAt.hour % 12;
    final minute = dueAt.minute.toString().padLeft(2, '0');
    final period = dueAt.hour < 12 ? 'AM' : 'PM';
    return 'Due ${dueAt.day}/${dueAt.month} at $hour:$minute $period';
  }
}
