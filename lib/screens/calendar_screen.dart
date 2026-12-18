import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../services/task_controller.dart';
import '../widgets/section_title.dart';
import '../widgets/task_card.dart';
import '../widgets/task_form.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    required this.controller,
    required this.onAddTask,
    super.key,
  });

  final TaskController controller;
  final VoidCallback onAddTask;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _selectedDate;
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedTasks =
        widget.controller.tasks
            .where((task) => task.isDueOn(_selectedDate))
            .toList()
          ..sort(_compareDue);
    return CustomScrollView(
      key: const PageStorageKey('calendar'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const SectionTitle('Calendar'),
              const SizedBox(height: 4),
              Text(
                'Plan your days, one task at a time.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Previous month',
                            onPressed: () => _changeMonth(-1),
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          Expanded(
                            child: Text(
                              MaterialLocalizations.of(context)
                                  .formatMonthYear(_visibleMonth),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Next month',
                            onPressed: () => _changeMonth(1),
                            icon: const Icon(Icons.chevron_right_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                            .map(
                              (day) => Expanded(
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      day,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: 42,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              mainAxisSpacing: 4,
                              crossAxisSpacing: 3,
                            ),
                        itemBuilder: (context, index) {
                          final firstDay = DateTime(
                            _visibleMonth.year,
                            _visibleMonth.month,
                          );
                          final offset = firstDay.weekday - 1;
                          final date = firstDay.add(
                            Duration(days: index - offset),
                          );
                          final inMonth = date.month == _visibleMonth.month;
                          final selected = _sameDay(date, _selectedDate);
                          final today = _sameDay(date, DateTime.now());
                          final hasTasks = widget.controller.tasks.any(
                            (task) => task.isDueOn(date),
                          );
                          return InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () => setState(() => _selectedDate = date),
                            child: Container(
                              decoration: BoxDecoration(
                                color: selected
                                    ? theme.colorScheme.primary
                                    : null,
                                borderRadius: BorderRadius.circular(13),
                                border: today && !selected
                                    ? Border.all(
                                        color: theme.colorScheme.primary,
                                      )
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '${date.day}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: !inMonth
                                          ? theme.colorScheme.outline
                                          : selected
                                          ? theme.colorScheme.onPrimary
                                          : null,
                                      fontWeight: selected || today
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Container(
                                    width: 4,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: hasTasks
                                          ? selected
                                                ? theme.colorScheme.onPrimary
                                                : theme.colorScheme.primary
                                          : Colors.transparent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _sameDay(_selectedDate, DateTime.now())
                              ? 'Today'
                              : MaterialLocalizations.of(context)
                                    .formatMediumDate(_selectedDate),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${selectedTasks.length} ${selectedTasks.length == 1 ? 'task' : 'tasks'} due',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => showTaskForm(
                      context,
                      widget.controller,
                      suggestedDate: _selectedDate,
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (selectedTasks.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_available_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 13),
                        const Expanded(
                          child: Text('No tasks due on this day.'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...selectedTasks.map(
                  (task) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TaskCard(task: task, controller: widget.controller),
                  ),
                ),
              if (widget.controller.tasks
                  .where((task) => task.dueAt == null)
                  .isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'No due date',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                ...widget.controller.tasks
                    .where((task) => task.dueAt == null && !task.isCompleted)
                    .take(3)
                    .map(
                      (task) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TaskCard(
                          task: task,
                          controller: widget.controller,
                        ),
                      ),
                    ),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  void _changeMonth(int amount) {
    setState(() {
      _visibleMonth = DateTime(
        _visibleMonth.year,
        _visibleMonth.month + amount,
      );
    });
  }

  bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  int _compareDue(TaskItem a, TaskItem b) {
    if (a.dueAt == null) return 1;
    if (b.dueAt == null) return -1;
    return a.dueAt!.compareTo(b.dueAt!);
  }
}
