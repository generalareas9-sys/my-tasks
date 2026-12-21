import 'package:material_ui/material_ui.dart';

import '../models/section_appearance.dart';
import '../services/task_controller.dart';
import '../widgets/section_title.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.controller,
    required this.onOpenBackup,
    super.key,
  });

  final TaskController controller;
  final VoidCallback onOpenBackup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      key: const PageStorageKey('settings'),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        const SectionTitle('Settings'),
        const SizedBox(height: 4),
        Text(
          'Make My Tasks feel like yours.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Appearance',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              _ThemeOption(
                title: 'Light',
                subtitle: 'A bright, clear workspace',
                icon: Icons.light_mode_outlined,
                selected: controller.themeMode == ThemeMode.light,
                onTap: () => controller.setThemeMode(ThemeMode.light),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              _ThemeOption(
                title: 'Dark',
                subtitle: 'Easy on the eyes at night',
                icon: Icons.dark_mode_outlined,
                selected: controller.themeMode == ThemeMode.dark,
                onTap: () => controller.setThemeMode(ThemeMode.dark),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              _ThemeOption(
                title: 'System default',
                subtitle: 'Follow your device settings',
                icon: Icons.brightness_auto_outlined,
                selected: controller.themeMode == ThemeMode.system,
                onTap: () => controller.setThemeMode(ThemeMode.system),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Section backgrounds',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              for (
                var index = 0;
                index < AppSection.values.length;
                index++
              ) ...[
                if (index > 0)
                  const Divider(height: 1, indent: 16, endIndent: 16),
                _BackgroundOption(
                  section: AppSection.values[index],
                  style: controller.backgroundFor(AppSection.values[index]),
                  onChanged: (style) =>
                      _setBackground(context, AppSection.values[index], style),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Notifications',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              SwitchListTile.adaptive(
                secondary: Icon(
                  Icons.notifications_active_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: const Text('Task reminders'),
                subtitle: Text(
                  !controller.notificationsAllowed
                      ? 'Notifications are blocked by the device. Grant permission to receive reminders.'
                      : 'Schedule local notifications for your tasks.',
                ),
                value: controller.notificationsEnabled,
                onChanged: (enabled) async {
                  try {
                    final granted = await controller.setNotificationsEnabled(
                      enabled,
                    );
                    if (enabled && !granted && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Notification permission is needed for reminders.',
                          ),
                        ),
                      );
                    }
                  } catch (error) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Could not update notification settings.',
                        ),
                      ),
                    );
                    FlutterError.reportError(
                      FlutterErrorDetails(
                        exception: error,
                        library: 'My Tasks',
                        context: ErrorDescription(
                          'while updating notification settings',
                        ),
                      ),
                    );
                  }
                },
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              if (!controller.notificationsAllowed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        try {
                          await controller.openNotificationSettings();
                        } catch (error) {
                          FlutterError.reportError(
                            FlutterErrorDetails(
                              exception: error,
                              library: 'My Tasks',
                              context: ErrorDescription(
                                'while opening notification settings',
                              ),
                            ),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not open notification settings.',
                                ),
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.settings_outlined),
                      label: const Text('Open notification settings'),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Upcoming reminders',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${controller.upcomingReminders.length}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (controller.upcomingReminders.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'No upcoming reminders. Set one while creating a task.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                ...controller.upcomingReminders.take(4).map((task) {
                  final reminder = task.reminderAt!;
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.alarm_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    title: Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${MaterialLocalizations.of(context).formatMediumDate(reminder)} · '
                      '${TimeOfDay.fromDateTime(reminder).format(context)}',
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Data',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: Icon(
              Icons.backup_outlined,
              color: theme.colorScheme.primary,
            ),
            title: const Text('Backup & restore'),
            subtitle: const Text(
              'Save or restore tasks, notes, and app settings',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenBackup,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'About',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  Icons.info_outline_rounded,
                  color: theme.colorScheme.primary,
                ),
                title: const Text('About My Tasks'),
                subtitle: const Text('Simple tools for a more focused day'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'My Tasks',
                  applicationVersion: '1.0.0',
                  applicationIcon: Image.asset(
                    'assets/brand/my_tasks_logo.png',
                    width: 48,
                    height: 48,
                    semanticLabel: 'My Tasks logo',
                  ),
                  children: const [
                    Text(
                      'A personal, offline-first task manager to help you '
                      'organize your day and make steady progress.',
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              const ListTile(
                leading: Icon(Icons.numbers_rounded),
                title: Text('App version'),
                trailing: Text('1.0.0'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            'Your tasks and notes are stored privately on this device.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _setBackground(
    BuildContext context,
    AppSection section,
    SectionBackgroundStyle style,
  ) async {
    try {
      await controller.setSectionBackground(section, style);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'My Tasks',
          context: ErrorDescription('while saving section appearance'),
        ),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save this background. $error')),
        );
      }
    }
  }
}

class _BackgroundOption extends StatelessWidget {
  const _BackgroundOption({
    required this.section,
    required this.style,
    required this.onChanged,
  });

  final AppSection section;
  final SectionBackgroundStyle style;
  final ValueChanged<SectionBackgroundStyle> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(switch (section) {
      AppSection.home => Icons.home_outlined,
      AppSection.tasks => Icons.checklist_rounded,
      AppSection.notes => Icons.sticky_note_2_outlined,
      AppSection.calendar => Icons.calendar_month_outlined,
    }, color: Theme.of(context).colorScheme.primary),
    title: Text(switch (section) {
      AppSection.home => 'Home',
      AppSection.tasks => 'Tasks',
      AppSection.notes => 'Notes',
      AppSection.calendar => 'Calendar',
    }),
    trailing: SizedBox(
      width: 146,
      child: DropdownButtonFormField<SectionBackgroundStyle>(
        key: ValueKey('${section.name}-${style.name}'),
        initialValue: style,
        isExpanded: true,
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          border: OutlineInputBorder(),
        ),
        items: SectionBackgroundStyle.values
            .map(
              (option) => DropdownMenuItem(
                value: option,
                child: Text(option.label, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    ),
  );
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(
        selected
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_unchecked_rounded,
        color: selected ? theme.colorScheme.primary : theme.colorScheme.outline,
      ),
    );
  }
}
