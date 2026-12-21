import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';

import '../models/task.dart';
import '../models/note.dart';
import 'notes_repository.dart';

class BackupInfo {
  const BackupInfo({
    required this.fileName,
    required this.createdAt,
    required this.sizeBytes,
    this.filePath,
  });

  final String fileName;
  final DateTime createdAt;
  final int sizeBytes;
  final String? filePath;

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

class BackupService {
  BackupService({
    this._preferences,
    this._backupDirectory,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const applicationId = 'com.example.my_first_app';
  static const formatVersion = 1;
  static const maximumBackupBytes = 25 * 1024 * 1024;
  static const metadataKey = 'my_tasks_backup_last_v1';
  static const _applicationKeyPrefix = 'my_tasks_';
  static const _tasksKey = 'my_tasks_items_v1';
  static const _themeKey = 'my_tasks_theme_v1';
  static const _notificationsKey = 'my_tasks_notifications_enabled_v1';
  static const _focusStateKey = 'my_tasks_focus_state_v1';
  static const _focusHistoryKey = 'my_tasks_focus_history_v1';

  SharedPreferences? _preferences;
  Directory? _backupDirectory;
  final DateTime Function() _clock;

  Future<BackupInfo> createBackup() async {
    final preferences = await _getPreferences();
    final createdAt = _clock();
    final data = _applicationData(preferences);
    final document = <String, Object?>{
      'applicationId': applicationId,
      'formatVersion': formatVersion,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'data': data,
    };
    final contents = const JsonEncoder.withIndent('  ').convert(document);
    final bytes = utf8.encode(contents);
    if (bytes.length > maximumBackupBytes) {
      throw const FormatException('The backup file exceeds the 25 MB limit.');
    }
    final fileName = _fileName(createdAt);
    final directory = await _getBackupDirectory();
    await directory.create(recursive: true);
    final actualFileName = await _uniqueFileName(
      directory,
      fileName,
      createdAt,
    );
    final file = File(
      '${directory.path}${Platform.pathSeparator}$actualFileName',
    );
    await file.writeAsBytes(bytes, flush: true);

    final info = BackupInfo(
      fileName: actualFileName,
      createdAt: createdAt,
      sizeBytes: bytes.length,
      filePath: file.path,
    );
    await preferences.setString(metadataKey, jsonEncode(_infoToJson(info)));
    return info;
  }

  Future<BackupInfo?> getLastBackup() async {
    final raw = (await _getPreferences()).getString(metadataKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return BackupInfo(
        fileName: json['fileName'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
        sizeBytes: (json['sizeBytes'] as num).toInt(),
        filePath: json['filePath'] as String?,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<Uri?> exportCopy(BackupInfo info) async {
    final path = info.filePath;
    if (path == null) {
      throw StateError('The local backup file is unavailable.');
    }
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('The local backup file no longer exists.');
    }
    return FilePickerSave.save(
      fileName: info.fileName,
      bytes: await file.readAsBytes(),
    );
  }

  Future<ValidatedBackup> validateBytes(Uint8List bytes) async {
    if (bytes.length > maximumBackupBytes) {
      throw const FormatException('The backup file exceeds the 25 MB limit.');
    }
    final text = utf8.decode(bytes, allowMalformed: false);
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The backup root must be a JSON object.');
    }
    if (decoded['applicationId'] != applicationId) {
      throw const FormatException(
        'This backup was created by a different application.',
      );
    }
    final version = decoded['formatVersion'];
    if (version is! int || version != formatVersion) {
      throw FormatException(
        'Backup format version "$version" is not supported.',
      );
    }
    final createdAt = decoded['createdAt'];
    if (createdAt is! String || DateTime.tryParse(createdAt) == null) {
      throw const FormatException(
        'The backup creation date is missing or invalid.',
      );
    }
    final rawData = decoded['data'];
    if (rawData is! Map<String, dynamic>) {
      throw const FormatException('The backup data section is missing.');
    }
    final data = _validateData(rawData);
    return ValidatedBackup(
      createdAt: DateTime.parse(createdAt).toLocal(),
      data: data,
    );
  }

  Future<void> restoreBytes(Uint8List bytes) async {
    final validated = await validateBytes(bytes);
    await restoreValidated(validated);
  }

  Future<void> restoreValidated(ValidatedBackup validated) async {
    final preferences = await _getPreferences();
    final previous = _applicationData(preferences, includeDefaults: false);
    try {
      await _replaceApplicationData(preferences, validated.data);
    } catch (error) {
      try {
        await _replaceApplicationData(preferences, previous);
      } catch (rollbackError, stackTrace) {
        Error.throwWithStackTrace(
          StateError('Restore failed and rollback also failed: $rollbackError'),
          stackTrace,
        );
      }
      rethrow;
    }
  }

  Map<String, Object?> _applicationData(
    SharedPreferences preferences, {
    bool includeDefaults = true,
  }) {
    final data = <String, Object?>{};
    for (final key in preferences.getKeys()) {
      if (!key.startsWith(_applicationKeyPrefix) || key == metadataKey) {
        continue;
      }
      final value = preferences.get(key);
      if (value != null) data[key] = value;
    }
    if (includeDefaults) {
      data.putIfAbsent(_tasksKey, () => '[]');
      data.putIfAbsent(_themeKey, () => 'dark');
      data.putIfAbsent(_notificationsKey, () => false);
      data.putIfAbsent(SharedPreferencesNotesRepository.notesKey, () => '[]');
      data.putIfAbsent(
        SharedPreferencesNotesRepository.categoriesKey,
        () => '[]',
      );
    }
    return data;
  }

  Map<String, Object?> _validateData(Map<String, dynamic> rawData) {
    final data = <String, Object?>{};
    for (final entry in rawData.entries) {
      if (!entry.key.startsWith(_applicationKeyPrefix) ||
          entry.key == metadataKey) {
        throw FormatException(
          'The backup contains an unsupported setting "${entry.key}".',
        );
      }
      data[entry.key] = _validatePreferenceValue(entry.value, entry.key);
    }
    if (!data.containsKey(_tasksKey)) {
      throw const FormatException('Required task data is missing.');
    }
    _validateTasks(data[_tasksKey]);
    _validateSettings(data);
    _validateFocusState(data);
    _validateFocusHistory(data);
    _validateNotes(data);

    data.putIfAbsent(_themeKey, () => 'dark');
    data.putIfAbsent(_notificationsKey, () => false);
    data.putIfAbsent(SharedPreferencesNotesRepository.notesKey, () => '[]');
    data.putIfAbsent(
      SharedPreferencesNotesRepository.categoriesKey,
      () => '[]',
    );
    return data;
  }

  void _validateNotes(Map<String, Object?> data) {
    final rawNotes = data[SharedPreferencesNotesRepository.notesKey];
    final rawCategories = data[SharedPreferencesNotesRepository.categoriesKey];
    if (rawNotes != null && rawNotes is! String) {
      throw const FormatException('Note data must be serialized JSON.');
    }
    if (rawCategories != null && rawCategories is! String) {
      throw const FormatException('Note folders must be serialized JSON.');
    }
    final categories = rawCategories == null
        ? <String>[]
        : _decodeJson(rawCategories as String, 'note folders');
    if (categories is! List<dynamic> ||
        categories.any((category) => category is! String) ||
        categories.any((category) => (category as String).trim().isEmpty) ||
        categories
                .map((category) => (category as String).toLowerCase())
                .toSet()
                .length !=
            categories.length) {
      throw const FormatException('Note folders contain invalid entries.');
    }
    final notes = rawNotes == null
        ? <dynamic>[]
        : _decodeJson(rawNotes as String, 'note data');
    if (notes is! List<dynamic>) {
      throw const FormatException('Note data must be a JSON array.');
    }
    final ids = <String>{};
    for (final value in notes) {
      if (value is! Map<String, dynamic>) {
        throw const FormatException('A note record is invalid.');
      }
      try {
        final note = NoteItem.fromJson(value);
        if (!ids.add(note.id)) {
          throw FormatException('Duplicate note ID "${note.id}".');
        }
        if (note.category != null && !categories.contains(note.category)) {
          throw const FormatException(
            'A note refers to a folder that does not exist.',
          );
        }
      } on FormatException catch (error) {
        throw FormatException('A note record is invalid: $error');
      } on TypeError catch (error) {
        throw FormatException('A note record is invalid: $error');
      }
    }
  }

  Object _validatePreferenceValue(Object? value, String key) {
    if (value == null) {
      throw FormatException('Backup setting "$key" cannot be null.');
    }
    if (value is String || value is bool || value is int || value is double) {
      return value;
    }
    if (value is List<dynamic> && value.every((item) => item is String)) {
      return value.cast<String>();
    }
    throw FormatException('Backup setting "$key" has an invalid value type.');
  }

  void _validateTasks(Object? rawTasks) {
    if (rawTasks is! String) {
      throw const FormatException('Task data must be serialized JSON.');
    }
    final decoded = _decodeJson(rawTasks, 'task data');
    if (decoded is! List<dynamic>) {
      throw const FormatException('Task data must be a JSON array.');
    }
    final ids = <String>{};
    for (final value in decoded) {
      if (value is! Map<String, dynamic>) {
        throw const FormatException('A task record is invalid.');
      }
      for (final required in [
        'id',
        'title',
        'category',
        'priority',
        'createdAt',
        'isCompleted',
      ]) {
        if (!value.containsKey(required)) {
          throw FormatException(
            'A task is missing required field "$required".',
          );
        }
      }
      if (value['id'] is! String ||
          (value['id'] as String).isEmpty ||
          value['title'] is! String ||
          (value['title'] as String).trim().isEmpty ||
          value['isCompleted'] is! bool ||
          value['category'] is! String ||
          value['priority'] is! String) {
        throw const FormatException('A task contains invalid required fields.');
      }
      if (!ids.add(value['id'] as String)) {
        throw FormatException('Duplicate task ID "${value['id']}".');
      }
      _requireDate(value['createdAt'], 'task creation date');
      for (final dateKey in [
        'dueAt',
        'completedAt',
        'reminderAt',
        'recurrenceEndDate',
      ]) {
        final date = value[dateKey];
        if (date != null) _requireDate(date, dateKey);
      }
      final subtasks = value['subtasks'];
      if (subtasks != null && subtasks is! List<dynamic>) {
        throw const FormatException('Task subtasks must be a JSON array.');
      }
      final tags = value['tags'];
      if (tags != null &&
          (tags is! List<dynamic> || tags.any((tag) => tag is! String))) {
        throw const FormatException('Task tags must be a list of strings.');
      }
      if (subtasks is List<dynamic>) {
        final subtaskIds = <String>{};
        for (final subtask in subtasks) {
          if (subtask is! Map<String, dynamic> ||
              subtask['id'] is! String ||
              subtask['title'] is! String ||
              subtask['createdAt'] is! String ||
              (subtask['isCompleted'] != null &&
                  subtask['isCompleted'] is! bool)) {
            throw const FormatException('A subtask record is invalid.');
          }
          if (!subtaskIds.add(subtask['id'] as String)) {
            throw FormatException('Duplicate subtask ID "${subtask['id']}".');
          }
          _requireDate(subtask['createdAt'], 'subtask creation date');
        }
      }
      try {
        TaskItem.fromJson(value);
      } on FormatException catch (error) {
        throw FormatException('A task record is invalid: $error');
      } on TypeError catch (error) {
        throw FormatException('A task record is invalid: $error');
      }
    }
  }

  void _validateSettings(Map<String, Object?> data) {
    final theme = data[_themeKey];
    if (theme != null &&
        (theme is! String ||
            !const {'light', 'dark', 'system'}.contains(theme))) {
      throw const FormatException('The saved theme setting is invalid.');
    }
    final notifications = data[_notificationsKey];
    if (notifications != null && notifications is! bool) {
      throw const FormatException('The notification setting is invalid.');
    }
  }

  void _validateFocusState(Map<String, Object?> data) {
    final rawState = data[_focusStateKey];
    if (rawState == null) return;
    if (rawState is! String) {
      throw const FormatException('Focus timer settings are invalid.');
    }
    final state = _decodeJson(rawState, 'focus timer settings');
    if (state is! Map<String, dynamic>) {
      throw const FormatException('Focus timer settings must be an object.');
    }
    for (final key in [
      'focusMinutes',
      'shortBreakMinutes',
      'longBreakMinutes',
      'completedInCycle',
      'remainingSeconds',
      'currentDurationSeconds',
    ]) {
      final value = state[key];
      if (value != null && value is! num) {
        throw FormatException('Focus timer setting "$key" is invalid.');
      }
    }
    for (final key in [
      'selectedTaskId',
      'selectedTaskTitle',
      'activeTaskId',
      'activeTaskTitle',
    ]) {
      if (state[key] != null && state[key] is! String) {
        throw FormatException('Focus timer setting "$key" is invalid.');
      }
    }
    if (state['mode'] != null &&
        !const {'focus', 'shortBreak', 'longBreak'}.contains(state['mode'])) {
      throw const FormatException('The saved focus timer mode is invalid.');
    }
    for (final key in ['endAt', 'activeStartedAt']) {
      if (state[key] != null) _requireDate(state[key], key);
    }
    if (state['isRunning'] != null && state['isRunning'] is! bool) {
      throw const FormatException('The saved focus timer state is invalid.');
    }
  }

  void _validateFocusHistory(Map<String, Object?> data) {
    final rawHistory = data[_focusHistoryKey];
    if (rawHistory == null) return;
    if (rawHistory is! String) {
      throw const FormatException('Focus history is invalid.');
    }
    final history = _decodeJson(rawHistory, 'focus history');
    if (history is! List<dynamic>) {
      throw const FormatException('Focus history must be a JSON array.');
    }
    final ids = <String>{};
    for (final entry in history) {
      if (entry is! Map<String, dynamic>) {
        throw const FormatException('A focus history record is invalid.');
      }
      for (final key in [
        'id',
        'startedAt',
        'endedAt',
        'durationSeconds',
        'status',
      ]) {
        if (!entry.containsKey(key)) {
          throw FormatException('A focus history record is missing "$key".');
        }
      }
      if (entry['id'] is! String ||
          entry['id'] == '' ||
          !ids.add(entry['id'] as String) ||
          entry['durationSeconds'] is! num ||
          (entry['durationSeconds'] as num) < 0 ||
          !const {
            'completed',
            'skipped',
            'interrupted',
          }.contains(entry['status'])) {
        throw const FormatException('A focus history record is invalid.');
      }
      for (final key in ['taskId', 'taskTitle']) {
        if (entry[key] != null && entry[key] is! String) {
          throw const FormatException(
            'A focus history task association is invalid.',
          );
        }
      }
      _requireDate(entry['startedAt'], 'focus start date');
      _requireDate(entry['endedAt'], 'focus end date');
    }
  }

  Object? _decodeJson(String json, String label) {
    try {
      return jsonDecode(json);
    } on FormatException {
      throw FormatException('The $label is corrupted.');
    }
  }

  void _requireDate(Object? value, String label) {
    if (value is! String || DateTime.tryParse(value) == null) {
      throw FormatException('The $label is invalid.');
    }
  }

  Future<void> _replaceApplicationData(
    SharedPreferences preferences,
    Map<String, Object?> data,
  ) async {
    for (final key in preferences.getKeys()) {
      if (key.startsWith(_applicationKeyPrefix) && key != metadataKey) {
        await preferences.remove(key);
      }
    }
    for (final entry in data.entries) {
      final value = entry.value;
      final success = switch (value) {
        String() => await preferences.setString(entry.key, value),
        bool() => await preferences.setBool(entry.key, value),
        int() => await preferences.setInt(entry.key, value),
        double() => await preferences.setDouble(entry.key, value),
        List<String>() => await preferences.setStringList(entry.key, value),
        _ => false,
      };
      if (!success) {
        throw StateError('Could not write backup setting "${entry.key}".');
      }
    }
  }

  Future<SharedPreferences> _getPreferences() async =>
      _preferences ??= await SharedPreferences.getInstance();

  Future<Directory> _getBackupDirectory() async =>
      _backupDirectory ??= Directory(
        '${(await getApplicationDocumentsDirectory()).path}'
        '${Platform.pathSeparator}backups',
      );

  String _fileName(DateTime date) =>
      'my_tasks_backup_${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}.json';

  Future<String> _uniqueFileName(
    Directory directory,
    String fileName,
    DateTime createdAt,
  ) async {
    if (!await File('${directory.path}${Platform.pathSeparator}$fileName')
        .exists()) {
      return fileName;
    }
    final date = fileName.substring(
      'my_tasks_backup_'.length,
      fileName.length - '.json'.length,
    );
    final timestamp =
        '${createdAt.hour.toString().padLeft(2, '0')}-'
        '${createdAt.minute.toString().padLeft(2, '0')}-'
        '${createdAt.second.toString().padLeft(2, '0')}';
    var candidate = 'my_tasks_backup_${date}_$timestamp.json';
    var suffix = 1;
    while (await File('${directory.path}${Platform.pathSeparator}$candidate')
        .exists()) {
      candidate = 'my_tasks_backup_${date}_${timestamp}_$suffix.json';
      suffix++;
    }
    return candidate;
  }

  Map<String, Object?> _infoToJson(BackupInfo info) => {
    'fileName': info.fileName,
    'createdAt': info.createdAt.toUtc().toIso8601String(),
    'sizeBytes': info.sizeBytes,
    'filePath': info.filePath,
  };
}

class ValidatedBackup {
  const ValidatedBackup({required this.createdAt, required this.data});

  final DateTime createdAt;
  final Map<String, Object?> data;
}

class FilePickerSave {
  static Future<Uri?> save({
    required String fileName,
    required Uint8List bytes,
  }) => FilePicker.saveFile(
    fileName: fileName,
    bytes: bytes,
    mimeType: 'application/json',
    dialogTitle: 'Save My Tasks backup',
  );
}
