import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/focus_session.dart';
import '../models/task.dart';
import '../services/focus_controller.dart';
import '../services/task_controller.dart';
import '../widgets/section_title.dart';

class FocusScreen extends StatelessWidget {
  const FocusScreen({
    required this.controller,
    required this.taskController,
    super.key,
  });

  final FocusController controller;
  final TaskController taskController;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Focus'),
      actions: [
        AnimatedBuilder(
          animation: controller,
          builder: (context, _) => IconButton(
            tooltip: 'Customize durations',
            onPressed: controller.hasActiveFocusSession || controller.isRunning
                ? null
                : () => _editDurations(context),
            icon: const Icon(Icons.tune_rounded),
          ),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: AnimatedBuilder(
        animation: Listenable.merge([controller, taskController]),
        builder: (context, _) {
          final theme = Theme.of(context);
          final activeFocus = controller.hasActiveFocusSession;
          final canChangeMode = !controller.isRunning && !activeFocus;
          final timerSize = math.min(
            MediaQuery.sizeOf(context).width - 56,
            310.0,
          );
          return ListView(
            key: const PageStorageKey('focus-screen-scroll'),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              if (!controller.notificationsAllowed) ...[
                _NotificationPermissionCard(
                  onEnable: () => _requestNotificationPermission(context),
                  onSettings: () => _openNotificationSettings(context),
                ),
                const SizedBox(height: 16),
              ],
              Center(
                child: Wrap(
                  spacing: 8,
                  children: FocusMode.values.map((mode) {
                    return ChoiceChip(
                      label: Text(mode.label),
                      selected: controller.mode == mode,
                      onSelected: canChangeMode
                          ? (_) => _runAction(
                              context,
                              'changing the focus mode',
                              () => controller.selectMode(mode),
                            )
                          : null,
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 22),
              Center(
                child: Container(
                  width: timerSize,
                  height: timerSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: theme.colorScheme.primary.withValues(
                          alpha: theme.brightness == Brightness.dark
                              ? .16
                              : .08,
                        ),
                        blurRadius: 35,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: controller.progress,
                          strokeWidth: 10,
                          strokeCap: StrokeCap.round,
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHighest,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              controller.mode.label.toUpperCase(),
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                letterSpacing: 1.8,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Semantics(
                              label:
                                  '${controller.remainingSeconds ~/ 60} minutes '
                                  '${controller.remainingSeconds % 60} seconds remaining',
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _formatTime(controller.remainingSeconds),
                                  key: const ValueKey('focus-countdown'),
                                  style: theme.textTheme.displayMedium
                                      ?.copyWith(
                                        fontSize: 56,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -2,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              controller.selectedTaskTitle ??
                                  'Focus on one thing at a time',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _SessionControls(
                controller: controller,
                onAction: (label, action) => _runAction(context, label, action),
              ),
              const SizedBox(height: 20),
              _TaskPicker(
                controller: controller,
                tasks: taskController.tasks,
                onAction: (label, action) => _runAction(context, label, action),
              ),
              const SizedBox(height: 24),
              Text(
                'Your focus stats',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: 'Sessions',
                      value: '${controller.completedSessions}',
                      icon: Icons.check_circle_outline_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      label: 'Total focus',
                      value: _formatMinutes(controller.totalFocusMinutes),
                      icon: Icons.hourglass_bottom_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: 'Today',
                      value: _formatMinutes(controller.dailyFocusMinutes),
                      icon: Icons.today_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      label: 'This week',
                      value: _formatMinutes(controller.weeklyFocusMinutes),
                      icon: Icons.date_range_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              SectionTitle('Focus by task'),
              const SizedBox(height: 10),
              if (controller.taskStatistics.isEmpty)
                _EmptyHistory(
                  message:
                      'Completed sessions linked to tasks will appear here.',
                )
              else
                Card(
                  child: Column(
                    children: controller.taskStatistics.take(5).map((stat) {
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.primaryContainer,
                          foregroundColor: theme.colorScheme.onPrimaryContainer,
                          child: const Icon(Icons.task_alt_rounded, size: 19),
                        ),
                        title: Text(
                          stat.taskTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${stat.sessions} ${stat.sessions == 1 ? 'session' : 'sessions'}',
                        ),
                        trailing: Text(_formatMinutes(stat.minutes)),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 26),
              SectionTitle('Focus history'),
              const SizedBox(height: 10),
              if (controller.history.isEmpty)
                const _EmptyHistory(
                  message:
                      'Your completed and interrupted focus sessions will '
                      'be saved here.',
                )
              else
                Card(
                  child: Column(
                    children: controller.history.take(20).map((entry) {
                      final date = MaterialLocalizations.of(context)
                          .formatMediumDate(entry.endedAt);
                      final time = TimeOfDay.fromDateTime(entry.endedAt)
                          .format(context);
                      final statusColor = switch (entry.status) {
                        FocusSessionStatus.completed =>
                          theme.colorScheme.primary,
                        FocusSessionStatus.skipped =>
                          theme.colorScheme.tertiary,
                        FocusSessionStatus.interrupted =>
                          theme.colorScheme.error,
                      };
                      return ListTile(
                        leading: Icon(
                          entry.status == FocusSessionStatus.completed
                              ? Icons.check_circle_rounded
                              : Icons.history_rounded,
                          color: statusColor,
                        ),
                        title: Text(
                          entry.taskTitle ?? 'Focus session',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text('$date · $time · ${entry.status.label}'),
                        trailing: Text(_formatSeconds(entry.durationSeconds)),
                      );
                    }).toList(),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );

  Future<void> _editDurations(BuildContext context) async {
    final result =
        await showDialog<({int focus, int shortBreak, int longBreak})>(
          context: context,
          builder: (_) => _FocusDurationDialog(
            focusMinutes: controller.focusMinutes,
            shortBreakMinutes: controller.shortBreakMinutes,
            longBreakMinutes: controller.longBreakMinutes,
          ),
        );
    if (result == null || !context.mounted) return;
    await _runAction(
      context,
      'saving focus durations',
      () => controller.updateDurations(
        focusMinutes: result.focus,
        shortBreakMinutes: result.shortBreak,
        longBreakMinutes: result.longBreak,
      ),
    );
  }

  Future<void> _requestNotificationPermission(BuildContext context) async {
    await _runAction(context, 'requesting notification permission', () async {
      final granted = await taskController.requestNotificationPermission();
      await controller.refresh();
      if (!granted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Allow notifications in Android settings to receive timer alerts.',
            ),
            duration: Duration(seconds: 4),
          ),
        );
      }
    });
  }

  Future<void> _openNotificationSettings(BuildContext context) async {
    await _runAction(
      context,
      'opening notification settings',
      taskController.openNotificationSettings,
    );
  }

  Future<void> _runAction(
    BuildContext context,
    String action,
    Future<void> Function() callback,
  ) async {
    try {
      await callback();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'My Tasks',
          context: ErrorDescription('while $action'),
        ),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not complete the action: $action.')),
        );
      }
    }
  }
}

class _SessionControls extends StatelessWidget {
  const _SessionControls({required this.controller, required this.onAction});

  final FocusController controller;
  final void Function(String, Future<void> Function()) onAction;

  @override
  Widget build(BuildContext context) {
    final isRunning = controller.isRunning;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.filledTonal(
          tooltip: 'Reset session',
          onPressed: () =>
              onAction('resetting the focus timer', controller.reset),
          icon: const Icon(Icons.replay_rounded),
        ),
        const SizedBox(width: 18),
        FilledButton.icon(
          key: const ValueKey('focus-start-pause'),
          onPressed: () => onAction(
            isRunning ? 'pausing the focus timer' : 'starting the focus timer',
            isRunning ? controller.pause : controller.start,
          ),
          icon: Icon(
            isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
          ),
          label: Text(
            isRunning
                ? 'Pause'
                : controller.canResume
                ? 'Resume'
                : 'Start',
          ),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 15),
          ),
        ),
        const SizedBox(width: 18),
        IconButton.filledTonal(
          tooltip: 'Skip session',
          onPressed: () => onAction('skipping the session', controller.skip),
          icon: const Icon(Icons.skip_next_rounded),
        ),
      ],
    );
  }
}

class _TaskPicker extends StatelessWidget {
  const _TaskPicker({
    required this.controller,
    required this.tasks,
    required this.onAction,
  });

  final FocusController controller;
  final List<TaskItem> tasks;
  final void Function(String, Future<void> Function()) onAction;

  @override
  Widget build(BuildContext context) {
    final canChange =
        !controller.isRunning && !controller.hasActiveFocusSession;
    final items = <DropdownMenuItem<String?>>[
      const DropdownMenuItem<String?>(
        value: null,
        child: Text(
          'No task · focus freely',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      if (controller.selectedTaskId != null &&
          !tasks.any((task) => task.id == controller.selectedTaskId))
        DropdownMenuItem<String?>(
          value: controller.selectedTaskId,
          child: Text(
            '${controller.selectedTaskTitle} · no longer available',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ...tasks.map(
        (task) => DropdownMenuItem<String?>(
          value: task.id,
          child: Text(
            task.isCompleted ? '${task.title} · completed' : task.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        child: DropdownButtonFormField<String?>(
          key: const ValueKey('focus-task-picker'),
          initialValue: controller.selectedTaskId,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Working on',
            prefixIcon: Icon(Icons.task_alt_rounded),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
          items: items,
          onChanged: canChange
              ? (id) {
                  TaskItem? task;
                  for (final item in tasks) {
                    if (item.id == id) {
                      task = item;
                      break;
                    }
                  }
                  onAction(
                    'selecting a focus task',
                    () => controller.selectTask(
                      taskId: id,
                      taskTitle: task?.title ?? controller.selectedTaskTitle,
                    ),
                  );
                }
              : null,
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, size: 21, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationPermissionCard extends StatelessWidget {
  const _NotificationPermissionCard({
    required this.onEnable,
    required this.onSettings,
  });

  final VoidCallback onEnable;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.notifications_off_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Timer alerts are off',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Allow notifications to be alerted when a focus session or break ends.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                TextButton(onPressed: onEnable, child: const Text('Allow')),
                TextButton(
                  onPressed: onSettings,
                  child: const Text('Device settings'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            Icons.hourglass_empty_rounded,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}

class _FocusDurationDialog extends StatefulWidget {
  const _FocusDurationDialog({
    required this.focusMinutes,
    required this.shortBreakMinutes,
    required this.longBreakMinutes,
  });

  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;

  @override
  State<_FocusDurationDialog> createState() => _FocusDurationDialogState();
}

class _FocusDurationDialogState extends State<_FocusDurationDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _focus = TextEditingController(
    text: widget.focusMinutes.toString(),
  );
  late final _shortBreak = TextEditingController(
    text: widget.shortBreakMinutes.toString(),
  );
  late final _longBreak = TextEditingController(
    text: widget.longBreakMinutes.toString(),
  );

  @override
  void dispose() {
    _focus.dispose();
    _shortBreak.dispose();
    _longBreak.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Focus durations'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _durationField(_focus, 'Focus minutes'),
          const SizedBox(height: 12),
          _durationField(_shortBreak, 'Short break minutes'),
          const SizedBox(height: 12),
          _durationField(_longBreak, 'Long break minutes'),
          const SizedBox(height: 8),
          Text(
            'Choose from 1 to 180 minutes. A long break follows every '
            '${FocusController.longBreakInterval} completed focus sessions.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );

  Widget _durationField(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(labelText: label, suffixText: 'min'),
        validator: (value) {
          final minutes = int.tryParse(value ?? '');
          if (minutes == null ||
              minutes < FocusController.minimumDurationMinutes ||
              minutes > FocusController.maximumDurationMinutes) {
            return 'Enter 1–180 minutes';
          }
          return null;
        },
      );

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, (
      focus: int.parse(_focus.text),
      shortBreak: int.parse(_shortBreak.text),
      longBreak: int.parse(_longBreak.text),
    ));
  }
}

String _formatTime(int seconds) {
  final minutes = seconds ~/ 60;
  final secondsPart = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:'
      '${secondsPart.toString().padLeft(2, '0')}';
}

String _formatMinutes(int minutes) {
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final remaining = minutes % 60;
  return remaining == 0 ? '${hours}h' : '${hours}h ${remaining}m';
}

String _formatSeconds(int seconds) {
  if (seconds < 60) return '<1 min';
  return _formatMinutes(seconds ~/ 60);
}
