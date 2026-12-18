import 'package:material_ui/material_ui.dart';

import '../models/analytics.dart';
import '../models/focus_session.dart';
import '../models/task.dart';
import '../services/analytics_service.dart';
import '../services/focus_controller.dart';
import '../services/task_controller.dart';
import '../widgets/section_title.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({
    required this.taskController,
    required this.focusController,
    super.key,
  });

  final TaskController taskController;
  final FocusController focusController;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final _analytics = const AnalyticsService();
  AnalyticsRange _range = AnalyticsRange.week;
  DateTime? _customStart;
  DateTime? _customEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        actions: [
          IconButton(
            tooltip: 'Custom date range',
            onPressed: _chooseCustomRange,
            icon: const Icon(Icons.calendar_month_outlined),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: Listenable.merge([
          widget.taskController,
          widget.focusController,
        ]),
        builder: (context, _) {
          final refreshed = _analytics.calculate(
            tasks: widget.taskController.tasks,
            focusHistory: widget.focusController.history,
            range: _range,
            customStart: _customStart,
            customEnd: _customEnd,
          );
          return SafeArea(
            top: false,
            child: CustomScrollView(
              key: const PageStorageKey('analytics-scroll'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: AnalyticsRange.values.map((range) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(_rangeLabel(range)),
                                selected: _range == range,
                                onSelected: (_) =>
                                    setState(() => _range = range),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        _rangeTitle(),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _OverallCard(analytics: refreshed),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              title: 'Completed',
                              value: '${refreshed.completedTasks}',
                              icon: Icons.check_circle_outline_rounded,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              title: 'Pending',
                              value: '${refreshed.pendingTasks}',
                              icon: Icons.pending_actions_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              title: 'Overdue',
                              value: '${refreshed.overdueTasks}',
                              icon: Icons.schedule_rounded,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              title: 'All tasks',
                              value: '${refreshed.totalTasks}',
                              icon: Icons.list_alt_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      SectionTitle('Selected period'),
                      const SizedBox(height: 10),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              _PeriodRow(
                                label: 'Created',
                                value: '${refreshed.createdInRange}',
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Completed',
                                value: '${refreshed.completedInRange}',
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Pending',
                                value: '${refreshed.pendingInRange}',
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Completion rate',
                                value:
                                    '${(refreshed.rangeCompletionRate * 100).round()}%',
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Weekly completions',
                                value: '${refreshed.weeklyCompletedTasks}',
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Most productive day',
                                value: refreshed.mostProductiveDay == null
                                    ? 'No data'
                                    : _shortDayLabel(
                                        refreshed.mostProductiveDay!,
                                      ),
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Monthly completion',
                                value:
                                    '${refreshed.monthlyCompletedTasks} completed',
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Monthly pending',
                                value: '${refreshed.monthlyPendingTasks}',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SectionTitle('Daily productivity'),
                      const SizedBox(height: 10),
                      _BarChart(
                        title: 'Tasks completed',
                        values: refreshed.daily
                            .map((day) => day.completedTasks.toDouble())
                            .toList(),
                        labels: refreshed.daily
                            .map((day) => _shortDayLabel(day.date))
                            .toList(),
                        color: theme.colorScheme.primary,
                        valueLabel: (value) => '${value.round()}',
                      ),
                      const SizedBox(height: 12),
                      _BarChart(
                        title: 'Focus time',
                        values: refreshed.daily
                            .map((day) => day.focusMinutes.toDouble())
                            .toList(),
                        labels: refreshed.daily
                            .map((day) => _shortDayLabel(day.date))
                            .toList(),
                        color: const Color(0xFFD18AFF),
                        valueLabel: (value) => '${value.round()}m',
                      ),
                      const SizedBox(height: 24),
                      SectionTitle('Focus analytics'),
                      const SizedBox(height: 10),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              _PeriodRow(
                                label: 'Completed sessions',
                                value: '${refreshed.completedFocusSessions}',
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Total focus',
                                value: _formatMinutes(
                                  refreshed.totalFocusMinutes,
                                ),
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Average session',
                                value: _formatMinutes(
                                  refreshed.averageFocusMinutes,
                                ),
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Focus today',
                                value: _formatMinutes(
                                  refreshed.dailyFocusMinutes,
                                ),
                              ),
                              const Divider(height: 18),
                              _PeriodRow(
                                label: 'Focus this week',
                                value: _formatMinutes(
                                  refreshed.weeklyFocusMinutes,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SectionTitle('Categories'),
                      const SizedBox(height: 10),
                      if (refreshed.categories.isEmpty)
                        const _EmptyAnalytics(
                          message: 'Category statistics will appear after tasks are created.',
                        )
                      else
                        ...refreshed.categories.map((category) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _CategoryCard(category: category),
                          );
                        }),
                      const SizedBox(height: 24),
                      SectionTitle('Focus history'),
                      const SizedBox(height: 10),
                      if (widget.focusController.history.isEmpty)
                        const _EmptyAnalytics(
                          message: 'Completed focus sessions will appear here.',
                        )
                      else
                        Card(
                          child: Column(
                            children: widget.focusController.history
                                .take(12)
                                .map((entry) {
                                  final date = MaterialLocalizations.of(context)
                                      .formatMediumDate(entry.endedAt);
                                  final statusColor =
                                      entry.status ==
                                          FocusSessionStatus.completed
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.onSurfaceVariant;
                                  return ListTile(
                                    leading: Icon(
                                      entry.status ==
                                              FocusSessionStatus.completed
                                          ? Icons.check_circle_outline_rounded
                                          : Icons.history_rounded,
                                      color: statusColor,
                                    ),
                                    title: Text(
                                      entry.taskTitle ?? 'Focus session',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      '$date · ${entry.status.label}',
                                    ),
                                    trailing: Text(
                                      _formatSeconds(entry.durationSeconds),
                                    ),
                                  );
                                })
                                .toList(),
                          ),
                        ),
                    ]),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _chooseCustomRange() async {
    final today = DateTime.now();
    final initialStart = _customStart ?? DateTime(today.year, today.month, 1);
    final initialEnd = _customEnd ?? today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year + 2),
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
    );
    if (picked == null) return;
    setState(() {
      _customStart = picked.start;
      _customEnd = picked.end;
      _range = AnalyticsRange.custom;
    });
  }

  String _rangeLabel(AnalyticsRange range) => switch (range) {
    AnalyticsRange.today => 'Today',
    AnalyticsRange.week => 'This week',
    AnalyticsRange.month => 'This month',
    AnalyticsRange.custom => 'Custom',
  };

  String _rangeTitle() {
    if (_range != AnalyticsRange.custom ||
        _customStart == null ||
        _customEnd == null) {
      return switch (_range) {
        AnalyticsRange.today => 'Today',
        AnalyticsRange.week => 'This week',
        AnalyticsRange.month => 'This month',
        AnalyticsRange.custom => 'Custom range',
      };
    }
    final start = MaterialLocalizations.of(context)
        .formatMediumDate(_customStart!);
    final end = MaterialLocalizations.of(context).formatMediumDate(_customEnd!);
    return '$start – $end';
  }

  String _shortDayLabel(DateTime date) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return weekdays[date.weekday - DateTime.monday];
  }
}

class _OverallCard extends StatelessWidget {
  const _OverallCard({required this.analytics});

  final ProductivityAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percentage = (analytics.overallCompletionRate * 100).round();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF682DE0), Color(0xFF963FFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$percentage%',
                  style: theme.textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Overall completion',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 62,
            height: 62,
            child: CircularProgressIndicator(
              value: analytics.overallCompletionRate,
              strokeWidth: 7,
              backgroundColor: Colors.white24,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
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
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    value,
                    style: theme.textTheme.titleLarge?.copyWith(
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

class _PeriodRow extends StatelessWidget {
  const _PeriodRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ),
      Text(
        value,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class _BarChart extends StatelessWidget {
  const _BarChart({
    required this.title,
    required this.values,
    required this.labels,
    required this.color,
    required this.valueLabel,
  });

  final String title;
  final List<double> values;
  final List<String> labels;
  final Color color;
  final String Function(double) valueLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maximum = values.isEmpty
        ? 1.0
        : values.reduce((a, b) => a > b ? a : b);
    final chartMax = maximum <= 0 ? 1.0 : maximum;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            if (values.isEmpty)
              const SizedBox(height: 100, child: Center(child: Text('No data')))
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final itemWidth = (constraints.maxWidth / values.length)
                      .clamp(42.0, double.infinity);
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: itemWidth * values.length,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(values.length, (index) {
                          final value = values[index];
                          final height = value == 0
                              ? 4.0
                              : 110 * (value / chartMax);
                          return SizedBox(
                            width: itemWidth,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    valueLabel(value),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    height: height,
                                    decoration: BoxDecoration(
                                      color: color,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                    labels[index],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});

  final CategoryAnalytics category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percentage = (category.completionRate * 100).round();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _categoryIcon(category.category),
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    category.category.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '$percentage%',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: category.completionRate,
                minHeight: 7,
                color: theme.colorScheme.primary,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              '${category.completed} completed · ${category.pending} pending',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _categoryIcon(TaskCategory category) => switch (category) {
    TaskCategory.personal => Icons.person_outline_rounded,
    TaskCategory.work => Icons.work_outline_rounded,
    TaskCategory.study => Icons.school_outlined,
    TaskCategory.shopping => Icons.shopping_bag_outlined,
    TaskCategory.health => Icons.favorite_outline_rounded,
    TaskCategory.other => Icons.category_outlined,
  };
}

class _EmptyAnalytics extends StatelessWidget {
  const _EmptyAnalytics({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Icon(
            Icons.insights_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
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
