import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../services/task_controller.dart';
import '../widgets/section_title.dart';
import '../widgets/task_card.dart';

enum _HomeTaskFilter { todo, today, upcoming, inProgress, completed }

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.controller,
    required this.onAddTask,
    required this.onViewAll,
    required this.onSearchTasks,
    required this.onOpenFocus,
    required this.onOpenAnalytics,
    super.key,
  });

  final TaskController controller;
  final VoidCallback onAddTask;
  final VoidCallback onViewAll;
  final ValueChanged<String> onSearchTasks;
  final VoidCallback onOpenFocus;
  final VoidCallback onOpenAnalytics;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  _HomeTaskFilter _filter = _HomeTaskFilter.todo;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final tasks = widget.controller.tasks;
    final dueToday = tasks.where((task) => task.isDueOn(now)).length;
    final visibleTasks = _tasksForFilter(tasks, now)..sort(_compareDue);
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    final date = MaterialLocalizations.of(context).formatFullDate(now);
    return Column(
      children: [
        Padding(
          key: const ValueKey('home-fixed-header'),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          greeting,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Your tasks',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                        onPressed: widget.onOpenFocus,
                        tooltip: 'Focus timer',
                        style: IconButton.styleFrom(
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHigh,
                          foregroundColor: theme.colorScheme.primary,
                          fixedSize: const Size(46, 46),
                        ),
                        icon: const Icon(Icons.timer_outlined),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        onPressed: widget.onOpenAnalytics,
                        tooltip: 'Productivity analytics',
                        style: IconButton.styleFrom(
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHigh,
                          foregroundColor: theme.colorScheme.primary,
                          fixedSize: const Size(46, 46),
                        ),
                        icon: const Icon(Icons.analytics_outlined),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        onPressed: widget.onViewAll,
                        tooltip: 'Search and filter tasks',
                        style: IconButton.styleFrom(
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHigh,
                          foregroundColor: theme.colorScheme.primary,
                          fixedSize: const Size(46, 46),
                        ),
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      date,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 17),
              TextField(
                key: const ValueKey('home-search'),
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: widget.onSearchTasks,
                decoration: InputDecoration(
                  hintText: 'Search your tasks',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'Search',
                    onPressed: () =>
                        widget.onSearchTasks(_searchController.text),
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: CustomScrollView(
            key: const PageStorageKey('home-content-scroll'),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 21, 20, 110),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Text(
                      'Your progress',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.2,
                      ),
                    ),
                    const SizedBox(height: 11),
                    _ProgressCard(
                      controller: widget.controller,
                      totalTodayTasks: dueToday,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _MetricCard(
                            title: 'Completed',
                            value: widget.controller.completedCount,
                            detail: 'of ${tasks.length} total',
                            icon: Icons.check_circle_outline_rounded,
                            accent: const Color(0xFFB995FF),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: _MetricCard(
                            title: 'In progress',
                            value: widget.controller.inProgressCount,
                            detail: '${widget.controller.overdueCount} overdue',
                            icon: Icons.timelapse_rounded,
                            accent: const Color(0xFFD8BCFF),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 23),
                    SectionTitle(
                      'All tasks',
                      action: 'View all',
                      onAction: widget.onViewAll,
                    ),
                    const SizedBox(height: 11),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _FilterChip(
                            label: 'To do',
                            count: widget.controller.pendingCount,
                            selected: _filter == _HomeTaskFilter.todo,
                            onTap: () => _selectFilter(_HomeTaskFilter.todo),
                          ),
                          _FilterChip(
                            label: 'Today',
                            count: widget.controller.todayCount,
                            selected: _filter == _HomeTaskFilter.today,
                            onTap: () => _selectFilter(_HomeTaskFilter.today),
                          ),
                          _FilterChip(
                            label: 'Upcoming',
                            count: _upcomingCount(tasks, now),
                            selected: _filter == _HomeTaskFilter.upcoming,
                            onTap: () =>
                                _selectFilter(_HomeTaskFilter.upcoming),
                          ),
                          _FilterChip(
                            label: 'In progress',
                            count: widget.controller.inProgressCount,
                            selected: _filter == _HomeTaskFilter.inProgress,
                            onTap: () =>
                                _selectFilter(_HomeTaskFilter.inProgress),
                          ),
                          _FilterChip(
                            label: 'Done',
                            count: widget.controller.completedCount,
                            selected: _filter == _HomeTaskFilter.completed,
                            onTap: () =>
                                _selectFilter(_HomeTaskFilter.completed),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (visibleTasks.isEmpty)
                      _EmptyTasks(filter: _filter, onAddTask: widget.onAddTask)
                    else
                      ...visibleTasks
                          .take(4)
                          .map(
                            (task) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: TaskCard(
                                task: task,
                                controller: widget.controller,
                              ),
                            ),
                          ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _selectFilter(_HomeTaskFilter filter) {
    setState(() => _filter = filter);
  }

  List<TaskItem> _tasksForFilter(List<TaskItem> tasks, DateTime now) {
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrow = todayStart.add(const Duration(days: 1));
    return tasks.where((task) {
      switch (_filter) {
        case _HomeTaskFilter.todo:
          return !task.isCompleted && !task.isInProgress;
        case _HomeTaskFilter.today:
          return task.isDueOn(now);
        case _HomeTaskFilter.upcoming:
          return !task.isCompleted &&
              task.dueAt != null &&
              !task.dueAt!.isBefore(tomorrow);
        case _HomeTaskFilter.inProgress:
          return task.isInProgress && !task.isCompleted;
        case _HomeTaskFilter.completed:
          return task.isCompleted;
      }
    }).toList();
  }

  int _upcomingCount(List<TaskItem> tasks, DateTime now) {
    final tomorrow = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));
    return tasks.where((task) {
      return !task.isCompleted &&
          task.dueAt != null &&
          !task.dueAt!.isBefore(tomorrow);
    }).length;
  }

  int _compareDue(TaskItem a, TaskItem b) {
    if (a.dueAt == null) return 1;
    if (b.dueAt == null) return -1;
    return a.dueAt!.compareTo(b.dueAt!);
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.controller,
    required this.totalTodayTasks,
  });

  final TaskController controller;
  final int totalTodayTasks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = controller.todayProgress;
    final completedToday = totalTodayTasks - controller.todayCount;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF682DE0), Color(0xFF963FFF), Color(0xFFB35DF4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: .18)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8A42F4).withValues(
              alpha: theme.brightness == Brightness.dark ? .27 : .14,
            ),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                '${(progress * 100).round()}%',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Track your task progress',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Completed',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: Colors.white.withValues(alpha: .24),
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              totalTodayTasks == 0
                  ? 'Add a task due today to track progress'
                  : '$completedToday/$totalTodayTasks tasks complete today',
              style: theme.textTheme.labelSmall?.copyWith(
                color: Colors.white.withValues(alpha: .9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
    required this.accent,
  });

  final String title;
  final int value;
  final String detail;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 35,
              height: 35,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 18, color: accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        '$value',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected
            ? theme.colorScheme.primary
            : theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: selected
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: .2)
                        : theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$count',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: selected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks({required this.filter, required this.onAddTask});

  final _HomeTaskFilter filter;
  final VoidCallback onAddTask;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = switch (filter) {
      _HomeTaskFilter.todo => 'You are all caught up.',
      _HomeTaskFilter.today => 'Nothing scheduled for today.',
      _HomeTaskFilter.upcoming => 'No upcoming tasks yet.',
      _HomeTaskFilter.inProgress => 'No tasks are in progress.',
      _HomeTaskFilter.completed => 'Completed tasks will show up here.',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(
              Icons.auto_awesome_outlined,
              color: theme.colorScheme.primary,
              size: 25,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
            TextButton(onPressed: onAddTask, child: const Text('Add')),
          ],
        ),
      ),
    );
  }
}
