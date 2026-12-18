import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'screens/calendar_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/backup_screen.dart';
import 'screens/focus_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tasks_screen.dart';
import 'services/focus_controller.dart';
import 'services/task_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/brand_splash.dart';
import 'widgets/task_form.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyTasksApp());
}

class MyTasksApp extends StatefulWidget {
  const MyTasksApp({super.key, this.controller, this.focusController});

  final TaskController? controller;
  final FocusController? focusController;

  @override
  State<MyTasksApp> createState() => _MyTasksAppState();
}

class _MyTasksAppState extends State<MyTasksApp> with WidgetsBindingObserver {
  late final TaskController _controller;
  late final FocusController _focusController;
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
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      if (!_controller.isLoaded) await _controller.load();
      await _focusController.load();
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
  const _AppShell({required this.controller, required this.focusController});

  final TaskController controller;
  final FocusController focusController;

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
      CalendarScreen(controller: widget.controller, onAddTask: _addTask),
      SettingsScreen(
        controller: widget.controller,
        onOpenBackup: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BackupScreen(
              taskController: widget.controller,
              focusController: widget.focusController,
            ),
          ),
        ),
      ),
    ];
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _selectedIndex, children: pages),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        onPressed: _addTask,
        tooltip: 'Add task',
        elevation: 10,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 29),
      ),
      bottomNavigationBar: BottomAppBar(
        height: 76,
        padding: const EdgeInsets.fromLTRB(10, 5, 10, 6),
        color: theme.colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        notchMargin: 7,
        shape: const CircularNotchedRectangle(),
        child: Row(
          children: [
            Expanded(
              child: _BottomDestination(
                label: 'Home',
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                selected: _selectedIndex == 0,
                onTap: () => setState(() => _selectedIndex = 0),
              ),
            ),
            Expanded(
              child: _BottomDestination(
                label: 'Tasks',
                icon: Icons.checklist_outlined,
                selectedIcon: Icons.checklist_rounded,
                selected: _selectedIndex == 1,
                onTap: () => setState(() => _selectedIndex = 1),
              ),
            ),
            const SizedBox(width: 72),
            Expanded(
              child: _BottomDestination(
                label: 'Calendar',
                icon: Icons.calendar_month_outlined,
                selectedIcon: Icons.calendar_month_rounded,
                selected: _selectedIndex == 2,
                onTap: () => setState(() => _selectedIndex = 2),
              ),
            ),
            Expanded(
              child: _BottomDestination(
                label: 'Settings',
                icon: Icons.settings_outlined,
                selectedIcon: Icons.settings_rounded,
                selected: _selectedIndex == 3,
                onTap: () => setState(() => _selectedIndex = 3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomDestination extends StatelessWidget {
  const _BottomDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 28,
                decoration: BoxDecoration(
                  color: selected
                      ? theme.colorScheme.primaryContainer
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  selected ? selectedIcon : icon,
                  color: selected
                      ? theme.colorScheme.onPrimaryContainer
                      : color,
                  size: 20,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
