import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'screens/calendar_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/backup_screen.dart';
import 'screens/focus_screen.dart';
import 'screens/home_screen.dart';
import 'screens/notes_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tasks_screen.dart';
import 'models/section_appearance.dart';
import 'services/focus_controller.dart';
import 'services/notes_controller.dart';
import 'services/task_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/brand_splash.dart';
import 'widgets/section_background.dart';
import 'widgets/task_form.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyTasksApp());
}

class MyTasksApp extends StatefulWidget {
  const MyTasksApp({
    super.key,
    this.controller,
    this.focusController,
    this.notesController,
  });

  final TaskController? controller;
  final FocusController? focusController;
  final NotesController? notesController;

  @override
  State<MyTasksApp> createState() => _MyTasksAppState();
}

class _MyTasksAppState extends State<MyTasksApp> with WidgetsBindingObserver {
  late final TaskController _controller;
  late final FocusController _focusController;
  late final NotesController _notesController;
  bool _showBrandSplash = true;
  bool _startupFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = widget.controller ?? TaskController();
    _focusController =
        widget.focusController ??
        FocusController(reminderService: _controller.reminderService);
    _notesController = widget.notesController ?? NotesController();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      if (!_controller.isLoaded) await _controller.load();
      await _focusController.load();
      if (!_notesController.isLoaded) await _notesController.load();
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (mounted) {
        setState(() {
          _startupFailed = false;
          _showBrandSplash = false;
        });
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'My Tasks',
          context: ErrorDescription('while loading saved application data'),
        ),
      );
      if (mounted) setState(() => _startupFailed = true);
    }
  }

  void _openStartupBackupRestore() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BackupScreen(
          taskController: _controller,
          focusController: _focusController,
          notesController: _notesController,
          onBackupRestored: () {
            if (!mounted) return;
            setState(() {
              _startupFailed = false;
              _showBrandSplash = false;
            });
          },
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _controller.isLoaded) {
      unawaited(_refreshReminders());
      if (_focusController.isLoaded) unawaited(_refreshFocusTimer());
    }
  }

  Future<void> _refreshFocusTimer() async {
    try {
      await _focusController.refresh();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'My Tasks',
          context: ErrorDescription('while refreshing the focus timer'),
        ),
      );
    }
  }

  Future<void> _refreshReminders() async {
    try {
      await _controller.refreshReminderState();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'My Tasks',
          context: ErrorDescription('while refreshing task reminders'),
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.controller == null) _controller.dispose();
    if (widget.focusController == null) _focusController.dispose();
    if (widget.notesController == null) _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => MaterialApp(
        title: 'My Tasks',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: _controller.themeMode,
        home: _startupFailed
            ? _StartupFailure(
                onRetry: _initialize,
                onRestoreBackup: _openStartupBackupRestore,
              )
            : _showBrandSplash
            ? const BrandSplash()
            : _AppShell(
                controller: _controller,
                focusController: _focusController,
                notesController: _notesController,
              ),
      ),
    );
  }
}

class _StartupFailure extends StatelessWidget {
  const _StartupFailure({required this.onRetry, required this.onRestoreBackup});

  final VoidCallback onRetry;
  final VoidCallback onRestoreBackup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 48,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'Saved data could not be loaded',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your saved data has not been deleted. Try again, or restore '
                  'a valid backup to recover access.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try again'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: onRestoreBackup,
                  icon: const Icon(Icons.restore_rounded),
                  label: const Text('Restore from backup'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppShell extends StatefulWidget {
  const _AppShell({
    required this.controller,
    required this.focusController,
    required this.notesController,
  });

  final TaskController controller;
  final FocusController focusController;
  final NotesController notesController;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  int _selectedIndex = 0;
  String _taskSearchQuery = '';

  void _addTask() => showTaskForm(context, widget.controller);

  void _searchTasks(String query) {
    setState(() {
      _taskSearchQuery = query;
      _selectedIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        controller: widget.controller,
        onAddTask: _addTask,
        onViewAll: () => setState(() => _selectedIndex = 1),
        onSearchTasks: _searchTasks,
        onOpenFocus: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => FocusScreen(
              controller: widget.focusController,
              taskController: widget.controller,
            ),
          ),
        ),
        onOpenAnalytics: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AnalyticsScreen(
              taskController: widget.controller,
              focusController: widget.focusController,
            ),
          ),
        ),
      ),
      TasksScreen(
        controller: widget.controller,
        onAddTask: _addTask,
        initialQuery: _taskSearchQuery,
      ),
      NotesScreen(controller: widget.notesController),
      CalendarScreen(controller: widget.controller, onAddTask: _addTask),
      SettingsScreen(
        controller: widget.controller,
        onOpenBackup: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BackupScreen(
              taskController: widget.controller,
              focusController: widget.focusController,
              notesController: widget.notesController,
            ),
          ),
        ),
      ),
    ];
    final theme = Theme.of(context);
    final navigationLabels = ['Home', 'Tasks', 'Notes', 'Calendar', 'Settings'];
    final navigationIcons = [
      Icons.home_outlined,
      Icons.checklist_outlined,
      Icons.sticky_note_2_outlined,
      Icons.calendar_month_outlined,
      Icons.settings_outlined,
    ];
    final selectedSection = switch (_selectedIndex) {
      0 => AppSection.home,
      1 => AppSection.tasks,
      2 => AppSection.notes,
      3 => AppSection.calendar,
      _ => null,
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= 700;
        final backgroundSection = selectedSection ?? AppSection.home;
        return Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                if (useRail)
                  NavigationRail(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: (index) =>
                        setState(() => _selectedIndex = index),
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: theme.colorScheme.surfaceContainerLow,
                    destinations: [
                      for (
                        var index = 0;
                        index < navigationLabels.length;
                        index++
                      )
                        NavigationRailDestination(
                          icon: Icon(navigationIcons[index]),
                          selectedIcon: Icon(_selectedIcon(index)),
                          label: Text(navigationLabels[index]),
                        ),
                    ],
                  ),
                Expanded(
                  child: SectionBackground(
                    section: backgroundSection,
                    style: selectedSection == null
                        ? SectionBackgroundStyle.solid
                        : widget.controller.backgroundFor(backgroundSection),
                    child: IndexedStack(index: _selectedIndex, children: pages),
                  ),
                ),
              ],
            ),
          ),
          floatingActionButton: _selectedIndex <= 1
              ? FloatingActionButton(
                  onPressed: _addTask,
                  tooltip: 'Add task',
                  child: const Icon(Icons.add_rounded),
                )
              : null,
          bottomNavigationBar: useRail
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedIndex = index),
                  destinations: [
                    for (
                      var index = 0;
                      index < navigationLabels.length;
                      index++
                    )
                      NavigationDestination(
                        icon: Icon(navigationIcons[index]),
                        selectedIcon: Icon(_selectedIcon(index)),
                        label: navigationLabels[index],
                      ),
                  ],
                ),
        );
      },
    );
  }

  IconData _selectedIcon(int index) => switch (index) {
    0 => Icons.home_rounded,
    1 => Icons.checklist_rounded,
    2 => Icons.sticky_note_2_rounded,
    3 => Icons.calendar_month_rounded,
    _ => Icons.settings_rounded,
  };
}
