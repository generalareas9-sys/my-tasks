import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../services/task_controller.dart';
import '../widgets/section_title.dart';
import '../widgets/task_card.dart';

enum _TaskView { all, today, upcoming, completed, overdue }

enum _CompletionFilter { any, pending, completed }

enum _TaskSort { created, dueDate, priority }

class TasksScreen extends StatefulWidget {
  const TasksScreen({
    required this.controller,
    required this.onAddTask,
    this.initialQuery = '',
    super.key,
  });

  final TaskController controller;
  final VoidCallback onAddTask;
  final String initialQuery;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final _searchController = TextEditingController();
  _TaskView _view = _TaskView.all;
  _CompletionFilter _completion = _CompletionFilter.any;
  _TaskSort _sort = _TaskSort.created;
  TaskCategory? _category;
  TaskPriority? _priority;

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.initialQuery;
  }

  @override
  void didUpdateWidget(covariant TasksScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery) {
      _searchController.value = TextEditingValue(
        text: widget.initialQuery,
        selection: TextSelection.collapsed(offset: widget.initialQuery.length),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<TaskItem> _visibleTasks() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrow = todayStart.add(const Duration(days: 1));
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.controller.tasks.where((task) {
      final inView = switch (_view) {
        _TaskView.all => true,
        _TaskView.today => task.isDueOn(now),
        _TaskView.upcoming =>
          !task.isCompleted &&
              task.dueAt != null &&
              !task.dueAt!.isBefore(tomorrow),
        _TaskView.completed => task.isCompleted,
        _TaskView.overdue => task.isOverdue,
      };
      final completionMatches = switch (_completion) {
        _CompletionFilter.any => true,
        _CompletionFilter.pending => !task.isCompleted,
        _CompletionFilter.completed => task.isCompleted,
      };
      return inView &&
          completionMatches &&
          (_category == null || task.category == _category) &&
          (_priority == null || task.priority == _priority) &&
          (query.isEmpty || task.title.toLowerCase().contains(query));
    }).toList();
    filtered.sort((a, b) {
      switch (_sort) {
        case _TaskSort.created:
          return b.createdAt.compareTo(a.createdAt);
        case _TaskSort.dueDate:
          if (a.dueAt == null) return b.dueAt == null ? 0 : 1;
          if (b.dueAt == null) return -1;
          return a.dueAt!.compareTo(b.dueAt!);
        case _TaskSort.priority:
          return a.priority.index.compareTo(b.priority.index);
      }
    });
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _visibleTasks();
    return CustomScrollView(
      key: const PageStorageKey('tasks'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const SectionTitle('Your tasks'),
              const SizedBox(height: 4),
              Text(
                '${widget.controller.tasks.length} tasks in your list',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                key: const ValueKey('tasks-search'),
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search tasks by title',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _openFilters,
                    icon: const Icon(Icons.filter_list_rounded),
                    label: Text(
                      _activeFilterCount == 0
                          ? 'Filter'
                          : 'Filter ($_activeFilterCount)',
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<_TaskSort>(
                    initialValue: _sort,
                    tooltip: 'Sort tasks',
                    onSelected: (value) => setState(() => _sort = value),
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: _TaskSort.created,
                        child: Text('Recently created'),
                      ),
                      PopupMenuItem(
                        value: _TaskSort.dueDate,
                        child: Text('Due date'),
                      ),
                      PopupMenuItem(
                        value: _TaskSort.priority,
                        child: Text('Priority'),
                      ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.sort_rounded, size: 18),
                          SizedBox(width: 6),
                          Text('Sort'),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Add task',
                    onPressed: widget.onAddTask,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _TaskView.values.map((view) {
                    final selected = view == _view;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_viewLabel(view)),
                        selected: selected,
                        onSelected: (_) => setState(() => _view = view),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 18),
              SectionTitle('${_viewLabel(_view)} · ${tasks.length}'),
              const SizedBox(height: 10),
              if (tasks.isEmpty)
                _EmptyTasks(
                  hasFilters:
                      _searchController.text.isNotEmpty ||
                      _activeFilterCount > 0,
                  onClear: () {
                    _searchController.clear();
                    setState(() {
                      _category = null;
                      _priority = null;
                      _completion = _CompletionFilter.any;
                    });
                  },
                  onAddTask: widget.onAddTask,
                )
              else
                ...tasks.map(
                  (task) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TaskCard(task: task, controller: widget.controller),
                  ),
                ),
            ]),
          ),
        ),
      ],
    );
  }

  int get _activeFilterCount =>
      (_category == null ? 0 : 1) +
      (_priority == null ? 0 : 1) +
      (_completion == _CompletionFilter.any ? 0 : 1);

  String _viewLabel(_TaskView view) => switch (view) {
    _TaskView.all => 'All',
    _TaskView.today => 'Today',
    _TaskView.upcoming => 'Upcoming',
    _TaskView.completed => 'Completed',
    _TaskView.overdue => 'Overdue',
  };

  Future<void> _openFilters() async {
    var category = _category;
    var priority = _priority;
    var completion = _completion;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Filter tasks',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<TaskCategory?>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  const DropdownMenuItem<TaskCategory?>(
                    value: null,
                    child: Text('All categories'),
                  ),
                  ...TaskCategory.values.map(
                    (item) => DropdownMenuItem<TaskCategory?>(
                      value: item,
                      child: Text(item.label),
                    ),
                  ),
                ],
                onChanged: (value) => setSheetState(() => category = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<TaskPriority?>(
                initialValue: priority,
                decoration: const InputDecoration(labelText: 'Priority'),
                items: [
                  const DropdownMenuItem<TaskPriority?>(
                    value: null,
                    child: Text('All priorities'),
                  ),
                  ...TaskPriority.values.map(
                    (item) => DropdownMenuItem<TaskPriority?>(
                      value: item,
                      child: Text(item.label),
                    ),
                  ),
                ],
                onChanged: (value) => setSheetState(() => priority = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<_CompletionFilter>(
                initialValue: completion,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(
                    value: _CompletionFilter.any,
                    child: Text('Any status'),
                  ),
                  DropdownMenuItem(
                    value: _CompletionFilter.pending,
                    child: Text('Pending'),
                  ),
                  DropdownMenuItem(
                    value: _CompletionFilter.completed,
                    child: Text('Completed'),
                  ),
                ],
                onChanged: (value) =>
                    setSheetState(() => completion = value ?? completion),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  TextButton(
                    onPressed: () => setSheetState(() {
                      category = null;
                      priority = null;
                      completion = _CompletionFilter.any;
                    }),
                    child: const Text('Clear'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        _category = category;
                        _priority = priority;
                        _completion = completion;
                      });
                      Navigator.pop(context);
                    },
                    child: const Text('Apply filters'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks({
    required this.hasFilters,
    required this.onClear,
    required this.onAddTask,
  });

  final bool hasFilters;
  final VoidCallback onClear;
  final VoidCallback onAddTask;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            hasFilters ? Icons.search_off_rounded : Icons.inbox_outlined,
            size: 38,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            hasFilters ? 'No matching tasks' : 'Nothing here yet',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            hasFilters
                ? 'Try adjusting your search or filters.'
                : 'Add a task to get your day moving.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: hasFilters ? onClear : onAddTask,
            child: Text(hasFilters ? 'Clear filters' : 'Create a task'),
          ),
        ],
      ),
    ),
  );
}
