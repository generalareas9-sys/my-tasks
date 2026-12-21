import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/focus_session.dart';
import 'package:my_first_app/models/note.dart';
import 'package:my_first_app/models/task.dart';
import 'package:my_first_app/services/backup_service.dart';
import 'package:my_first_app/services/notes_repository.dart';
import 'package:my_first_app/services/task_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_task_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'backup creation serializes app settings, tasks, and focus data',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'my_tasks_backup',
      );
      addTearDown(() => directory.delete(recursive: true));
      final preferences = await SharedPreferences.getInstance();
      final completedAt = DateTime(2026, 12, 18, 12);
      final task = TaskItem(
        id: 'repeat-task',
        title: 'Weekly review',
        description: 'Read project notes',
        category: TaskCategory.work,
        priority: TaskPriority.high,
        createdAt: DateTime(2026, 12, 1),
        dueAt: DateTime(2026, 12, 18, 13),
        isCompleted: true,
        completedAt: completedAt,
        reminderAt: DateTime(2026, 12, 18, 12, 30),
        recurrence: TaskRecurrence.weekly,
        recurrenceWeekdays: const [DateTime.friday],
        recurrenceEndDate: DateTime(2027, 1, 1),
        recurrenceSeriesId: 'repeat-series',
        subtasks: [
          SubtaskItem(
            id: 'sub-1',
            title: 'Review notes',
            createdAt: DateTime(2026, 12, 1),
            isCompleted: true,
          ),
        ],
      );
      final history = FocusHistoryEntry(
        id: 'focus-1',
        startedAt: DateTime(2026, 12, 18, 11),
        endedAt: DateTime(2026, 12, 18, 11, 25),
        durationSeconds: 25 * 60,
        status: FocusSessionStatus.completed,
        taskId: task.id,
        taskTitle: task.title,
      );
      final note = NoteItem(
        id: 'note-backup',
        title: 'Project thoughts',
        content: 'Review the draft',
        createdAt: DateTime(2026, 12, 18, 8),
        updatedAt: DateTime(2026, 12, 18, 9),
        category: 'Work ideas',
        tags: const ['project'],
        tables: const [
          NoteTable(
            id: 'notes-table',
            columns: ['Milestone', 'Owner'],
            rows: [
              ['Research', 'Alex'],
            ],
          ),
        ],
      );
      await preferences.setString(
        'my_tasks_items_v1',
        jsonEncode([task.toJson()]),
      );
      await preferences.setString('my_tasks_theme_v1', 'system');
      await preferences.setBool('my_tasks_notifications_enabled_v1', true);
      await preferences.setString(
        'my_tasks_focus_state_v1',
        jsonEncode({'focusMinutes': 25, 'mode': 'focus'}),
      );
      await preferences.setString(
        'my_tasks_focus_history_v1',
        jsonEncode([history.toJson()]),
      );
      await preferences.setString(
        SharedPreferencesNotesRepository.notesKey,
        jsonEncode([note.toJson()]),
      );
      await preferences.setString(
        SharedPreferencesNotesRepository.categoriesKey,
        jsonEncode(['Work ideas']),
      );

      final service = BackupService(
        preferences: preferences,
        backupDirectory: directory,
        clock: () => DateTime(2026, 12, 18, 19, 50),
      );
      final info = await service.createBackup();
      final file = File(info.filePath!);
      final contents = jsonDecode(await file.readAsString()) as Map;
      final data = contents['data'] as Map;
      final tasks = jsonDecode(data['my_tasks_items_v1'] as String) as List;

      expect(info.fileName, 'my_tasks_backup_2026-12-18.json');
      expect(info.sizeBytes, await file.length());
      expect(contents['applicationId'], BackupService.applicationId);
      expect(contents['formatVersion'], BackupService.formatVersion);
      expect(tasks.single['completedAt'], completedAt.toIso8601String());
      expect(tasks.single['recurrence'], 'weekly');
      expect(tasks.single['subtasks'].single['isCompleted'], isTrue);
      expect(data['my_tasks_theme_v1'], 'system');
      expect(
        jsonDecode(data['my_tasks_focus_history_v1'] as String).single['id'],
        'focus-1',
      );
      expect(
        jsonDecode(data[SharedPreferencesNotesRepository.notesKey] as String)
            .single['id'],
        'note-backup',
      );
      final savedNote =
          jsonDecode(data[SharedPreferencesNotesRepository.notesKey] as String)
                  .single
              as Map;
      expect(savedNote['tables'].single['columns'], ['Milestone', 'Owner']);
    },
  );

  test('empty app creates a valid restorable backup', () async {
    final directory = await Directory.systemTemp.createTemp('empty_backup');
    addTearDown(() => directory.delete(recursive: true));
    final service = BackupService(
      preferences: await SharedPreferences.getInstance(),
      backupDirectory: directory,
      clock: () => DateTime(2026, 12, 18),
    );
    final info = await service.createBackup();
    final bytes = await File(info.filePath!).readAsBytes();
    final backup = await service.validateBytes(Uint8List.fromList(bytes));

    expect(jsonDecode(backup.data['my_tasks_items_v1']! as String), isEmpty);
    expect(backup.data['my_tasks_theme_v1'], 'dark');
    expect(backup.data['my_tasks_notifications_enabled_v1'], isFalse);
    expect(
      jsonDecode(
        backup.data[SharedPreferencesNotesRepository.notesKey]! as String,
      ),
      isEmpty,
    );
  });

  test(
    'creating another backup never overwrites an earlier same-day file',
    () async {
      final directory = await Directory.systemTemp.createTemp('no_overwrite');
      addTearDown(() => directory.delete(recursive: true));
      final preferences = await SharedPreferences.getInstance();
      final service = BackupService(
        preferences: preferences,
        backupDirectory: directory,
        clock: () => DateTime(2026, 12, 18, 19, 50, 20),
      );

      final first = await service.createBackup();
      await preferences.setString('my_tasks_theme_v1', 'light');
      final second = await service.createBackup();

      expect(first.fileName, 'my_tasks_backup_2026-12-18.json');
      expect(second.fileName, 'my_tasks_backup_2026-12-18_19-50-20.json');
      expect(await Directory(directory.path).list().length, 2);
      final firstBackup = jsonDecode(
        await File(first.filePath!).readAsString(),
      ) as Map<String, dynamic>;
      expect(firstBackup['data']['my_tasks_theme_v1'], 'dark');
    },
  );

  test(
    'restore recovers task, recurrence, subtasks, focus history, and settings',
    () async {
      final directory = await Directory.systemTemp.createTemp('restore_backup');
      addTearDown(() => directory.delete(recursive: true));
      final preferences = await SharedPreferences.getInstance();
      final service = BackupService(
        preferences: preferences,
        backupDirectory: directory,
        clock: () => DateTime(2026, 12, 18, 9),
      );
      final task = TaskItem(
        id: 'original',
        title: 'Recurring task',
        description: 'Test',
        category: TaskCategory.study,
        priority: TaskPriority.medium,
        createdAt: DateTime(2026, 12, 10),
        dueAt: DateTime(2026, 12, 18),
        isCompleted: true,
        completedAt: DateTime(2026, 12, 18, 8),
        recurrence: TaskRecurrence.monthly,
        recurrenceAnchorDay: 18,
        recurrenceSeriesId: 'series',
        subtasks: [
          SubtaskItem(
            id: 'child',
            title: 'Checklist item',
            createdAt: DateTime(2026, 12, 10),
            isCompleted: true,
          ),
        ],
      );
      final focus = FocusHistoryEntry(
        id: 'history',
        startedAt: DateTime(2026, 12, 18, 7),
        endedAt: DateTime(2026, 12, 18, 7, 25),
        durationSeconds: 1500,
        status: FocusSessionStatus.completed,
      );
      final note = NoteItem(
        id: 'note-original',
        title: 'Restorable note',
        content: 'Saved content',
        createdAt: DateTime(2026, 12, 18, 6),
        updatedAt: DateTime(2026, 12, 18, 7),
        category: 'Ideas',
      );
      await preferences.setString(
        'my_tasks_items_v1',
        jsonEncode([task.toJson()]),
      );
      await preferences.setString('my_tasks_theme_v1', 'light');
      await preferences.setBool('my_tasks_notifications_enabled_v1', true);
      await preferences.setString(
        'my_tasks_focus_history_v1',
        jsonEncode([focus.toJson()]),
      );
      await preferences.setString(
        SharedPreferencesNotesRepository.notesKey,
        jsonEncode([note.toJson()]),
      );
      await preferences.setString(
        SharedPreferencesNotesRepository.categoriesKey,
        jsonEncode(['Ideas']),
      );
      final info = await service.createBackup();
      final bytes = Uint8List.fromList(
        await File(info.filePath!).readAsBytes(),
      );

      await preferences.setString('my_tasks_items_v1', '[]');
      await preferences.setString('my_tasks_theme_v1', 'dark');
      await preferences.setBool('my_tasks_notifications_enabled_v1', false);
      await service.restoreBytes(bytes);

      final restored = TaskItem.fromJson(
        (jsonDecode(preferences.getString('my_tasks_items_v1')!).single
            as Map<String, dynamic>),
      );
      final restoredFocus = FocusHistoryEntry.fromJson(
        (jsonDecode(preferences.getString('my_tasks_focus_history_v1')!).single
            as Map<String, dynamic>),
      );
      expect(restored.title, task.title);
      expect(restored.completedAt, task.completedAt);
      expect(restored.recurrence, TaskRecurrence.monthly);
      expect(restored.recurrenceSeriesId, 'series');
      expect(restored.subtasks.single.isCompleted, isTrue);
      expect(restoredFocus.id, 'history');
      expect(preferences.getString('my_tasks_theme_v1'), 'light');
      expect(preferences.getBool('my_tasks_notifications_enabled_v1'), isTrue);
      final restoredNote = NoteItem.fromJson(
        (jsonDecode(
              preferences.getString(SharedPreferencesNotesRepository.notesKey)!,
            ).single
            as Map<String, dynamic>),
      );
      expect(restoredNote.title, 'Restorable note');
      expect(restoredNote.category, 'Ideas');
    },
  );

  test('invalid JSON, app, version, missing fields, and duplicate tasks do not mutate data', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('my_tasks_items_v1', '[]');
    await preferences.setString('unrelated_preference', 'keep');
    final service = BackupService(preferences: preferences);

    final invalids = <Uint8List>[
      Uint8List.fromList(utf8.encode('{bad json')),
      _backup({'applicationId': 'other'}),
      _backup({'formatVersion': 99}),
      _backup({'data': <String, Object?>{}}),
      _backup({
        'data': {'my_tasks_items_v1': 'not-json'},
      }),
      _backup({
        'data': {
          'my_tasks_items_v1': jsonEncode([
            _minimalTask('duplicate'),
            _minimalTask('duplicate'),
          ]),
        },
      }),
      _backup({
        'data': {
          'my_tasks_items_v1': jsonEncode([
            {..._minimalTask('invalid-tags'), 'tags': 'not-a-list'},
          ]),
        },
      }),
      _backup({
        'data': {
          'my_tasks_items_v1': '[]',
          SharedPreferencesNotesRepository.notesKey: jsonEncode([
            {'id': 'incomplete'},
          ]),
        },
      }),
    ];
    for (final bytes in invalids) {
      await expectLater(service.restoreBytes(bytes), throwsFormatException);
      expect(preferences.getString('my_tasks_items_v1'), '[]');
      expect(preferences.getString('unrelated_preference'), 'keep');
    }
  });

  test(
    'older v1 backup without newer optional fields remains compatible',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final service = BackupService(preferences: preferences);
      final oldTask = {
        'id': 'legacy',
        'title': 'Legacy task',
        'description': '',
        'category': 'personal',
        'priority': 'medium',
        'createdAt': '2026-12-10T09:00:00.000',
        'dueAt': null,
        'isCompleted': false,
      };
      final oldBackup = _backup({
        'data': {
          'my_tasks_items_v1': jsonEncode([oldTask]),
        },
      });

      await service.restoreBytes(oldBackup);
      final restored = TaskItem.fromJson(
        (jsonDecode(preferences.getString('my_tasks_items_v1')!).single
            as Map<String, dynamic>),
      );
      expect(restored.completedAt, isNull);
      expect(restored.subtasks, isEmpty);
      expect(restored.recurrence, TaskRecurrence.none);
      expect(preferences.getString('my_tasks_theme_v1'), 'dark');
      expect(preferences.getBool('my_tasks_notifications_enabled_v1'), isFalse);
    },
  );

  test('restoring refreshed task reminders does not duplicate or retain old reminders', () async {
    final directory = await Directory.systemTemp.createTemp('reminder_backup');
    addTearDown(() => directory.delete(recursive: true));
    final preferences = await SharedPreferences.getInstance();
    final reminders = FakeTaskReminderService();
    final controller = TaskController(reminderService: reminders);
    await controller.load();
    await controller.setNotificationsEnabled(true);
    final now = DateTime.now();
    await controller.addTask(
      title: 'Old task',
      description: '',
      category: TaskCategory.personal,
      priority: TaskPriority.low,
      dueAt: now.add(const Duration(hours: 3)),
      reminderAt: now.add(const Duration(hours: 2)),
    );
    final oldId = controller.tasks.single.id;

    final restoredTask = TaskItem(
      id: 'restored-task',
      title: 'Restored task',
      description: '',
      category: TaskCategory.work,
      priority: TaskPriority.high,
      createdAt: now,
      dueAt: now.add(const Duration(hours: 4)),
      isCompleted: false,
      reminderAt: now.add(const Duration(hours: 1)),
    );
    await preferences.setString(
      'my_tasks_items_v1',
      jsonEncode([restoredTask.toJson()]),
    );
    final service = BackupService(
      preferences: preferences,
      backupDirectory: directory,
    );
    final info = await service.createBackup();
    final bytes = Uint8List.fromList(await File(info.filePath!).readAsBytes());
    await service.restoreBytes(bytes);
    await controller.reloadAfterBackupRestore();

    expect(reminders.cancelled, contains(oldId));
    expect(reminders.scheduled.keys, ['restored-task']);
    await controller.reloadAfterBackupRestore();
    expect(reminders.scheduled.keys, ['restored-task']);
    controller.dispose();
  });
}

Map<String, Object?> _minimalTask(String id) => {
  'id': id,
  'title': 'Task',
  'category': 'personal',
  'priority': 'medium',
  'createdAt': '2026-12-18T10:00:00.000',
  'isCompleted': false,
};

Uint8List _backup(Map<String, Object?> overrides) {
  final document = <String, Object?>{
    'applicationId': BackupService.applicationId,
    'formatVersion': BackupService.formatVersion,
    'createdAt': '2026-12-18T10:00:00.000Z',
    'data': {'my_tasks_items_v1': '[]'},
    ...overrides,
  };
  return Uint8List.fromList(utf8.encode(jsonEncode(document)));
}
