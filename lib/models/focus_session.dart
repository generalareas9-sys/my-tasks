import 'package:material_ui/material_ui.dart';

enum FocusMode { focus, shortBreak, longBreak }

extension FocusModeLabel on FocusMode {
  String get label => switch (this) {
    FocusMode.focus => 'Focus',
    FocusMode.shortBreak => 'Short break',
    FocusMode.longBreak => 'Long break',
  };
}

enum FocusSessionStatus { completed, skipped, interrupted }

extension FocusSessionStatusLabel on FocusSessionStatus {
  String get label => switch (this) {
    FocusSessionStatus.completed => 'Completed',
    FocusSessionStatus.skipped => 'Skipped',
    FocusSessionStatus.interrupted => 'Interrupted',
  };
}

@immutable
class FocusHistoryEntry {
  const FocusHistoryEntry({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.durationSeconds,
    required this.status,
    this.taskId,
    this.taskTitle,
  });

  final String id;
  final DateTime startedAt;
  final DateTime endedAt;
  final int durationSeconds;
  final FocusSessionStatus status;
  final String? taskId;
  final String? taskTitle;

  Map<String, Object?> toJson() => {
    'id': id,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'endedAt': endedAt.toUtc().toIso8601String(),
    'durationSeconds': durationSeconds,
    'status': status.name,
    'taskId': taskId,
    'taskTitle': taskTitle,
  };

  factory FocusHistoryEntry.fromJson(Map<String, dynamic> json) =>
      FocusHistoryEntry(
        id: json['id'] as String,
        startedAt: DateTime.parse(json['startedAt'] as String).toLocal(),
        endedAt: DateTime.parse(json['endedAt'] as String).toLocal(),
        durationSeconds: (json['durationSeconds'] as num).toInt(),
        status: FocusSessionStatus.values.firstWhere(
          (status) => status.name == json['status'],
          orElse: () => FocusSessionStatus.interrupted,
        ),
        taskId: json['taskId'] as String?,
        taskTitle: json['taskTitle'] as String?,
      );
}

@immutable
class FocusTaskStat {
  const FocusTaskStat({
    required this.taskId,
    required this.taskTitle,
    required this.sessions,
    required this.minutes,
  });

  final String taskId;
  final String taskTitle;
  final int sessions;
  final int minutes;
}
