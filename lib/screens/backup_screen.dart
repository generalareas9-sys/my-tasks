import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../services/backup_service.dart';
import '../services/focus_controller.dart';
import '../services/notes_controller.dart';
import '../services/task_controller.dart';
import '../widgets/section_title.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({
    required this.taskController,
    required this.focusController,
    required this.notesController,
    this.onBackupRestored,
    super.key,
  });

  final TaskController taskController;
  final FocusController focusController;
  final NotesController notesController;
  final VoidCallback? onBackupRestored;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final _backupService = BackupService();
  BackupInfo? _lastBackup;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _loadLastBackup();
  }

  Future<void> _loadLastBackup() async {
    try {
      final backup = await _backupService.getLastBackup();
      if (mounted) setState(() => _lastBackup = backup);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'loading backup details');
    }
  }

  Future<void> _createBackup() async {
    await _runBusy('creating a backup', () async {
      final backup = await _backupService.createBackup();
      if (!mounted) return;
      setState(() => _lastBackup = backup);
      _showMessage('Backup created: ${backup.fileName}');
    });
  }

  Future<void> _shareBackup() async {
    final backup = _lastBackup;
    if (backup == null || backup.filePath == null) return;
    await _runBusy('sharing the backup', () async {
      final file = File(backup.filePath!);
      if (!await file.exists()) {
        throw StateError(
          'The backup file could not be found. Create it again.',
        );
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: 'My Tasks backup',
          text: 'My Tasks offline backup file',
        ),
      );
    });
  }

  Future<void> _exportBackup() async {
    final backup = _lastBackup;
    if (backup == null) return;
    await _runBusy('exporting the backup', () async {
      final uri = await _backupService.exportCopy(backup);
      if (uri != null && mounted) {
        _showMessage('Backup copy saved.');
      }
    });
  }

  Future<void> _selectBackup() async {
    await _runBusy('selecting a backup file', () async {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        dialogTitle: 'Select a My Tasks backup',
      );
      if (result.isEmpty) return;
      final bytes = await result.single.readAsBytes();
      final validated = await _backupService.validateBytes(bytes);
      if (!mounted) return;
      final confirmed = await _confirmRestore(validated);
      if (!confirmed || !mounted) return;

      await _backupService.restoreValidated(validated);
      await widget.taskController.reloadAfterBackupRestore();
      await widget.focusController.reloadAfterBackupRestore();
      await widget.notesController.reloadAfterBackupRestore();
      widget.onBackupRestored?.call();
      if (mounted) _showMessage('Backup restored successfully.');
    });
  }

  Future<bool> _confirmRestore(ValidatedBackup backup) async {
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(backup.createdAt);
    final time = TimeOfDay.fromDateTime(backup.createdAt).format(context);
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: Icon(
              Icons.restore_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('Replace current app data?'),
            content: Text(
              'This will replace tasks, notes, reminders, focus sessions, '
              'and preferences with the contents of the backup created on '
              '$date at $time. This cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Restore backup'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _runBusy(String action, Future<void> Function() callback) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await callback();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, action);
      if (mounted) {
        _showMessage('Could not complete: $action. $error');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _reportError(Object error, StackTrace stackTrace, String action) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'My Tasks',
        context: ErrorDescription('while $action'),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backup = _lastBackup;
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & restore')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Text(
            'Keep your data safe',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Create an offline copy of your tasks, notes, checklists, '
            'reminders, focus history, and preferences.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.cloud_download_outlined,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Local backup',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Backup files stay on this device unless you choose to '
                    'share or export a copy.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isBusy ? null : _createBackup,
                      icon: const Icon(Icons.backup_outlined),
                      label: const Text('Create Backup'),
                    ),
                  ),
                  if (backup != null) ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 8),
                    SectionTitle('Latest backup'),
                    const SizedBox(height: 10),
                    _BackupDetail(
                      icon: Icons.insert_drive_file_outlined,
                      label: backup.fileName,
                    ),
                    const SizedBox(height: 8),
                    _BackupDetail(
                      icon: Icons.schedule_rounded,
                      label:
                          '${MaterialLocalizations.of(context).formatMediumDate(backup.createdAt)} · '
                          '${TimeOfDay.fromDateTime(backup.createdAt).format(context)}',
                    ),
                    const SizedBox(height: 8),
                    _BackupDetail(
                      icon: Icons.data_usage_outlined,
                      label: backup.formattedSize,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _isBusy ? null : _shareBackup,
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('Share'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _isBusy ? null : _exportBackup,
                          icon: const Icon(Icons.save_alt_rounded),
                          label: const Text('Export a copy'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.restore_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('Restore from file'),
                  subtitle: const Text('Choose a My Tasks .json backup'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _isBusy ? null : _selectBackup,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 19,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Restoring replaces current app data. The backup '
                          'is checked before any changes are made, and '
                          'notes are reloaded, and scheduled reminders are '
                          'refreshed afterward.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_isBusy) ...[
            const SizedBox(height: 22),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}

class _BackupDetail extends StatelessWidget {
  const _BackupDetail({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        icon,
        size: 17,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    ],
  );
}
