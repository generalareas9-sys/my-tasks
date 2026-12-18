import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/focus_session.dart';
import 'task_reminder_service.dart';

class FocusController extends ChangeNotifier {
  FocusController({required this.reminderService, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _stateKey = 'my_tasks_focus_state_v1';
  static const _historyKey = 'my_tasks_focus_history_v1';
  static const longBreakInterval = 4;
  static const minimumDurationMinutes = 1;
  static const maximumDurationMinutes = 180;

  final TaskReminderService reminderService;
  final DateTime Function() _clock;
  SharedPreferences? _preferences;
  final List<FocusHistoryEntry> _history = [];
  Timer? _ticker;
  int _focusMinutes = 25;
  int _shortBreakMinutes = 5;
  int _longBreakMinutes = 15;
  int _completedInCycle = 0;
  FocusMode _mode = FocusMode.focus;
  bool _isRunning = false;
  bool _isPaused = false;
  bool _isLoaded = false;
  bool _notificationsAllowed = false;
  bool _finishing = false;
  DateTime? _endAt;
  DateTime? _activeStartedAt;
  int? _activeDurationSeconds;
  int _currentDurationSeconds = 25 * 60;
  int _remainingSeconds = 25 * 60;
  String? _selectedTaskId;
  String? _selectedTaskTitle;
  String? _activeTaskId;
  String? _activeTaskTitle;

  int get focusMinutes => _focusMinutes;
  int get shortBreakMinutes => _shortBreakMinutes;
  int get longBreakMinutes => _longBreakMinutes;
  FocusMode get mode => _mode;
  bool get isRunning => _isRunning;
  bool get canResume => _isPaused || _activeStartedAt != null;
  bool get isLoaded => _isLoaded;
  bool get notificationsAllowed => _notificationsAllowed;
  bool get hasActiveFocusSession => _activeStartedAt != null;
  String? get selectedTaskId => _selectedTaskId;
  String? get selectedTaskTitle => _selectedTaskTitle;
  DateTime? get endAt => _endAt;
  int get completedInCycle => _completedInCycle;
  List<FocusHistoryEntry> get history => List.unmodifiable(_history);

  int get remainingSeconds {
    if (!_isRunning || _endAt == null) return _remainingSeconds;
    return math.max(
      0,
      (_endAt!.difference(_clock()).inMilliseconds + 999) ~/ 1000,
    );
  }

  double get progress {
    if (_currentDurationSeconds <= 0) return 0;
    return (1 - remainingSeconds / _currentDurationSeconds).clamp(0, 1);
  }

  int get completedSessions => _history
      .where((entry) => entry.status == FocusSessionStatus.completed)
      .length;

  int get totalFocusSeconds => _history
      .where((entry) => entry.status == FocusSessionStatus.completed)
      .fold(0, (total, entry) => total + entry.durationSeconds);

  int get totalFocusMinutes => totalFocusSeconds ~/ 60;

  int get dailyFocusMinutes {
    final now = _clock();
    return _minutesFor(
      _history.where(
        (entry) =>
            entry.status == FocusSessionStatus.completed &&
            _isSameDate(entry.endedAt, now),
      ),
    );
  }

  int get weeklyFocusMinutes {
    final now = _clock();
    final startOfWeek = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - DateTime.monday));
    return _minutesFor(
      _history.where(
        (entry) =>
            entry.status == FocusSessionStatus.completed &&
            !entry.endedAt.isBefore(startOfWeek),
      ),
    );
  }

  List<FocusTaskStat> get taskStatistics {
    final grouped = <String, List<FocusHistoryEntry>>{};
    for (final entry in _history) {
      if (entry.status != FocusSessionStatus.completed ||
          entry.taskId == null ||
          entry.taskTitle == null) {
        continue;
      }
      grouped.putIfAbsent(entry.taskId!, () => []).add(entry);
    }
    final stats = grouped.entries.map((entry) {
      final sessions = entry.value;
      return FocusTaskStat(
        taskId: entry.key,
        taskTitle: sessions.first.taskTitle!,
        sessions: sessions.length,
        minutes:
            sessions.fold<int>(
              0,
              (total, session) => total + session.durationSeconds,
            ) ~/
            60,
      );
    }).toList()..sort((a, b) => b.sessions.compareTo(a.sessions));
    return List.unmodifiable(stats);
  }

  Future<void> load() async {
    if (_isLoaded) return;
    _preferences ??= await SharedPreferences.getInstance();
    await reminderService.initialize();
    _notificationsAllowed = await reminderService.notificationsAllowed();

    final rawHistory = _preferences!.getString(_historyKey);
    if (rawHistory != null) {
      final decoded = jsonDecode(rawHistory) as List<dynamic>;
      _history
        ..clear()
        ..addAll(
          decoded.map(
            (item) => FocusHistoryEntry.fromJson(item as Map<String, dynamic>),
          ),
        );
    }

    final rawState = _preferences!.getString(_stateKey);
    if (rawState != null) {
      _restoreState(jsonDecode(rawState) as Map<String, dynamic>);
    }
    _isLoaded = true;

    if (_isRunning) {
      if (remainingSeconds == 0) {
        await _finishCurrentSession();
      } else {
        await _synchronizeCompletionNotification();
        _startTicker();
      }
    }
    notifyListeners();
  }

  Future<void> reloadAfterBackupRestore() async {
    _ticker?.cancel();
    _ticker = null;
    await reminderService.cancelFocusCompletion();
    _history.clear();
    _focusMinutes = 25;
    _shortBreakMinutes = 5;
    _longBreakMinutes = 15;
    _completedInCycle = 0;
    _mode = FocusMode.focus;
    _isRunning = false;
    _isPaused = false;
    _endAt = null;
    _activeStartedAt = null;
    _activeDurationSeconds = null;
    _currentDurationSeconds = 25 * 60;
    _remainingSeconds = 25 * 60;
    _selectedTaskId = null;
    _selectedTaskTitle = null;
    _activeTaskId = null;
    _activeTaskTitle = null;
    _isLoaded = false;
    await load();
  }

  Future<void> selectTask({String? taskId, String? taskTitle}) async {
    if (_isRunning || _activeStartedAt != null) return;
    _selectedTaskId = taskId;
    _selectedTaskTitle = taskId == null ? null : taskTitle;
    await _persist();
    notifyListeners();
  }

  Future<void> selectMode(FocusMode mode) async {
    if (_isRunning || _activeStartedAt != null || _mode == mode) return;
    _mode = mode;
    _currentDurationSeconds = _durationFor(mode) * 60;
    _remainingSeconds = _currentDurationSeconds;
    _isPaused = false;
    await _persist();
    notifyListeners();
  }

  Future<void> updateDurations({
    required int focusMinutes,
    required int shortBreakMinutes,
    required int longBreakMinutes,
  }) async {
    for (final duration in [
      focusMinutes,
      shortBreakMinutes,
      longBreakMinutes,
    ]) {
      if (duration < minimumDurationMinutes ||
          duration > maximumDurationMinutes) {
        throw RangeError.range(
          duration,
          minimumDurationMinutes,
          maximumDurationMinutes,
          'duration',
        );
      }
    }
    if (_isRunning || _activeStartedAt != null) {
      throw StateError('Pause and reset the focus session before editing.');
    }
    _focusMinutes = focusMinutes;
    _shortBreakMinutes = shortBreakMinutes;
    _longBreakMinutes = longBreakMinutes;
    _currentDurationSeconds = _durationFor(_mode) * 60;
    _remainingSeconds = _currentDurationSeconds;
    _isPaused = false;
    await _persist();
    notifyListeners();
  }

  Future<void> start() async {
    if (_isRunning) return;
    if (_remainingSeconds <= 0) {
      _currentDurationSeconds = _durationFor(_mode) * 60;
      _remainingSeconds = _currentDurationSeconds;
    }
    final now = _clock();
    if (_mode == FocusMode.focus && _activeStartedAt == null) {
      _activeStartedAt = now;
      _activeDurationSeconds = _remainingSeconds;
      _activeTaskId = _selectedTaskId;
      _activeTaskTitle = _selectedTaskTitle;
    }
    _endAt = now.add(Duration(seconds: _remainingSeconds));
    _isRunning = true;
    _isPaused = false;
    await _persist();
    _startTicker();
    notifyListeners();
    await _synchronizeCompletionNotification();
  }

  Future<void> pause() async {
    if (!_isRunning) return;
    if (remainingSeconds == 0) {
      await _finishCurrentSession();
      return;
    }
    _remainingSeconds = remainingSeconds;
    _isRunning = false;
    _isPaused = true;
    _endAt = null;
    _ticker?.cancel();
    _ticker = null;
    await _persist();
    notifyListeners();
    await reminderService.cancelFocusCompletion();
  }

  Future<void> resume() => start();

  Future<void> reset() async {
    if (_isRunning && remainingSeconds == 0) {
      await _finishCurrentSession();
      return;
    }
    if (_activeStartedAt != null) {
      _recordFocus(FocusSessionStatus.interrupted);
    }
    _activeStartedAt = null;
    _activeDurationSeconds = null;
    _activeTaskId = null;
    _activeTaskTitle = null;
    _isRunning = false;
    _isPaused = false;
    _endAt = null;
    _ticker?.cancel();
    _ticker = null;
    _currentDurationSeconds = _durationFor(_mode) * 60;
    _remainingSeconds = _currentDurationSeconds;
    await _persist();
    notifyListeners();
    await reminderService.cancelFocusCompletion();
  }

  Future<void> skip() async {
    if (_isRunning && remainingSeconds == 0) {
      await _finishCurrentSession();
      return;
    }
    final skippedFocus = _mode == FocusMode.focus;
    if (skippedFocus && _activeStartedAt != null) {
      if (_isRunning) _remainingSeconds = remainingSeconds;
      _recordFocus(FocusSessionStatus.skipped);
    }
    _activeStartedAt = null;
    _activeDurationSeconds = null;
    _activeTaskId = null;
    _activeTaskTitle = null;
    _isRunning = false;
    _isPaused = false;
    _endAt = null;
    _ticker?.cancel();
    _ticker = null;
    _mode = skippedFocus ? FocusMode.shortBreak : FocusMode.focus;
    _currentDurationSeconds = _durationFor(_mode) * 60;
    _remainingSeconds = _currentDurationSeconds;
    await _persist();
    notifyListeners();
    await reminderService.cancelFocusCompletion();
  }

  Future<void> refresh() async {
    if (!_isLoaded) return;
    _notificationsAllowed = await reminderService.notificationsAllowed();
    if (_isRunning) {
      if (remainingSeconds == 0) {
        await _finishCurrentSession();
        return;
      }
      await _synchronizeCompletionNotification();
      _startTicker();
    }
    notifyListeners();
  }

  Future<void> _finishCurrentSession() async {
    if (_finishing) return;
    _finishing = true;
    try {
      if (_mode == FocusMode.focus) {
        _recordFocus(FocusSessionStatus.completed);
        _completedInCycle++;
        if (_completedInCycle >= longBreakInterval) {
          _completedInCycle = 0;
          _mode = FocusMode.longBreak;
        } else {
          _mode = FocusMode.shortBreak;
        }
        _activeStartedAt = null;
        _activeDurationSeconds = null;
        _activeTaskId = null;
        _activeTaskTitle = null;
      } else {
        _mode = FocusMode.focus;
      }
      _isRunning = false;
      _isPaused = false;
      _endAt = null;
      _ticker?.cancel();
      _ticker = null;
      _currentDurationSeconds = _durationFor(_mode) * 60;
      _remainingSeconds = _currentDurationSeconds;
      await _persist();
      notifyListeners();
    } finally {
      _finishing = false;
    }
  }

  void _recordFocus(FocusSessionStatus status) {
    final startedAt = _activeStartedAt;
    if (startedAt == null) return;
    final endedAt = _clock();
    final plannedSeconds = _activeDurationSeconds ?? _currentDurationSeconds;
    final durationSeconds = status == FocusSessionStatus.completed
        ? plannedSeconds
        : math.max(0, plannedSeconds - _remainingAt(_clock()));
    _history.insert(
      0,
      FocusHistoryEntry(
        id: '${endedAt.microsecondsSinceEpoch}_${_history.length}',
        startedAt: startedAt,
        endedAt: endedAt,
        durationSeconds: durationSeconds,
        status: status,
        taskId: _activeTaskId,
        taskTitle: _activeTaskTitle,
      ),
    );
  }

  int _remainingAt(DateTime now) {
    if (!_isRunning || _endAt == null) return _remainingSeconds;
    return math.max(0, (_endAt!.difference(now).inMilliseconds + 999) ~/ 1000);
  }

  void _startTicker() {
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isRunning) return;
      if (remainingSeconds == 0) {
        unawaited(_finishCurrentSession());
      } else {
        notifyListeners();
      }
    });
  }

  Future<void> _synchronizeCompletionNotification() async {
    final endAt = _endAt;
    if (!_isRunning || endAt == null || !_notificationsAllowed) {
      await reminderService.cancelFocusCompletion();
      return;
    }
    final isFocus = _mode == FocusMode.focus;
    await reminderService.scheduleFocusCompletion(
      scheduledAt: endAt,
      title: isFocus ? 'Focus session complete' : 'Break is over',
      body: isFocus
          ? 'Time to take a break. Great work!'
          : 'Your break is finished. Ready to focus?',
    );
  }

  Future<void> _persist() async {
    _preferences ??= await SharedPreferences.getInstance();
    await _preferences!.setString(
      _stateKey,
      jsonEncode({
        'focusMinutes': _focusMinutes,
        'shortBreakMinutes': _shortBreakMinutes,
        'longBreakMinutes': _longBreakMinutes,
        'completedInCycle': _completedInCycle,
        'mode': _mode.name,
        'isRunning': _isRunning,
        'isPaused': _isPaused,
        'endAt': _endAt?.toUtc().toIso8601String(),
        'remainingSeconds': _remainingSeconds,
        'currentDurationSeconds': _currentDurationSeconds,
        'selectedTaskId': _selectedTaskId,
        'selectedTaskTitle': _selectedTaskTitle,
        'activeStartedAt': _activeStartedAt?.toUtc().toIso8601String(),
        'activeDurationSeconds': _activeDurationSeconds,
        'activeTaskId': _activeTaskId,
        'activeTaskTitle': _activeTaskTitle,
      }),
    );
    await _preferences!.setString(
      _historyKey,
      jsonEncode(_history.map((entry) => entry.toJson()).toList()),
    );
  }

  void _restoreState(Map<String, dynamic> json) {
    _focusMinutes = _readDuration(json['focusMinutes'], 25);
    _shortBreakMinutes = _readDuration(json['shortBreakMinutes'], 5);
    _longBreakMinutes = _readDuration(json['longBreakMinutes'], 15);
    _completedInCycle = ((json['completedInCycle'] as num?)?.toInt() ?? 0)
        .clamp(0, longBreakInterval - 1);
    _mode = FocusMode.values.firstWhere(
      (mode) => mode.name == json['mode'],
      orElse: () => FocusMode.focus,
    );
    _remainingSeconds = math.max(
      0,
      (json['remainingSeconds'] as num?)?.toInt() ?? _durationFor(_mode) * 60,
    );
    _currentDurationSeconds = math.max(
      1,
      (json['currentDurationSeconds'] as num?)?.toInt() ??
          _durationFor(_mode) * 60,
    );
    _selectedTaskId = json['selectedTaskId'] as String?;
    _selectedTaskTitle = json['selectedTaskTitle'] as String?;
    _activeStartedAt = _readDate(json['activeStartedAt']);
    _activeDurationSeconds = (json['activeDurationSeconds'] as num?)?.toInt();
    _activeTaskId = json['activeTaskId'] as String?;
    _activeTaskTitle = json['activeTaskTitle'] as String?;
    _isRunning = json['isRunning'] == true;
    _isPaused = json['isPaused'] == true;
    _endAt = _readDate(json['endAt']);
    if (_isRunning && _endAt == null) {
      _isRunning = false;
    }
  }

  int _readDuration(Object? value, int fallback) {
    final minutes = (value as num?)?.toInt() ?? fallback;
    return minutes.clamp(minimumDurationMinutes, maximumDurationMinutes);
  }

  DateTime? _readDate(Object? value) {
    if (value is! String) return null;
    return DateTime.parse(value).toLocal();
  }

  int _durationFor(FocusMode mode) => switch (mode) {
    FocusMode.focus => _focusMinutes,
    FocusMode.shortBreak => _shortBreakMinutes,
    FocusMode.longBreak => _longBreakMinutes,
  };

  int _minutesFor(Iterable<FocusHistoryEntry> entries) =>
      entries.fold<int>(0, (total, entry) => total + entry.durationSeconds) ~/
      60;

  bool _isSameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
