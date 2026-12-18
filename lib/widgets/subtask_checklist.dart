import 'package:material_ui/material_ui.dart';

import '../models/task.dart';

class SubtaskChecklist extends StatefulWidget {
  const SubtaskChecklist({
    required this.subtasks,
    required this.onChanged,
    super.key,
  });

  final List<SubtaskItem> subtasks;
  final Future<void> Function(List<SubtaskItem>) onChanged;

  @override
  State<SubtaskChecklist> createState() => _SubtaskChecklistState();
}

class _SubtaskChecklistState extends State<SubtaskChecklist> {
  late List<SubtaskItem> _subtasks;

  @override
  void initState() {
    super.initState();
    _subtasks = List.of(widget.subtasks);
  }

  @override
  void didUpdateWidget(covariant SubtaskChecklist oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameItems(_subtasks, widget.subtasks)) {
      _subtasks = List.of(widget.subtasks);
    }
  }

  bool _sameItems(List<SubtaskItem> first, List<SubtaskItem> second) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      final a = first[index];
      final b = second[index];
      if (a.id != b.id ||
          a.title != b.title ||
          a.isCompleted != b.isCompleted ||
          a.createdAt != b.createdAt) {
        return false;
      }
    }
    return true;
  }

  Future<void> _commit(List<SubtaskItem> updated) async {
    final previous = _subtasks;
    final next = List<SubtaskItem>.unmodifiable(updated);
    setState(() => _subtasks = next);
    try {
      await widget.onChanged(next);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() => _subtasks = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save checklist changes.')),
        );
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'My Tasks',
          context: ErrorDescription('while saving a task checklist'),
        ),
      );
    }
  }

  Future<void> _addSubtask() async {
    final title = await _editTitle();
    if (title == null) return;
    final subtask = SubtaskItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      createdAt: DateTime.now(),
    );
    await _commit([..._subtasks, subtask]);
  }

  Future<void> _editSubtask(SubtaskItem subtask) async {
    final title = await _editTitle(initialTitle: subtask.title);
    if (title == null || title == subtask.title) return;
    await _commit([
      for (final item in _subtasks)
        if (item.id == subtask.id) item.copyWith(title: title) else item,
    ]);
  }

  Future<String?> _editTitle({String? initialTitle}) async {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) =>
          _SubtaskTitleDialog(initialTitle: initialTitle),
    );
  }

  Future<void> _deleteSubtask(SubtaskItem subtask) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete subtask?'),
        content: Text(
          '"${subtask.title}" will be removed from this checklist.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _commit(_subtasks.where((item) => item.id != subtask.id).toList());
  }

  Future<void> _toggleSubtask(SubtaskItem subtask, bool? completed) async {
    await _commit([
      for (final item in _subtasks)
        if (item.id == subtask.id)
          item.copyWith(isCompleted: completed ?? false)
        else
          item,
    ]);
  }

  Future<void> _reorderSubtasks(int oldIndex, int newIndex) async {
    final reordered = List<SubtaskItem>.of(_subtasks);
    final item = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, item);
    await _commit(reordered);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final completed = _subtasks.where((item) => item.isCompleted).length;
    final progress = _subtasks.isEmpty ? 0.0 : completed / _subtasks.length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Checklist',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('add-subtask'),
                  onPressed: _addSubtask,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add subtask'),
                ),
              ],
            ),
            if (_subtasks.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Break this task into smaller steps.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else ...[
              Row(
                children: [
                  Text(
                    '$completed of ${_subtasks.length} complete',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(progress * 100).round()}%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: _subtasks.length,
                onReorderItem: _reorderSubtasks,
                itemBuilder: (context, index) {
                  final subtask = _subtasks[index];
                  return ListTile(
                    key: ValueKey(subtask.id),
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    leading: Checkbox.adaptive(
                      key: ValueKey('subtask-checkbox-${subtask.id}'),
                      value: subtask.isCompleted,
                      onChanged: (value) => _toggleSubtask(subtask, value),
                      visualDensity: VisualDensity.compact,
                    ),
                    title: Text(
                      subtask.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        decoration: subtask.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: subtask.isCompleted
                            ? theme.colorScheme.onSurfaceVariant
                            : null,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: ValueKey('edit-subtask-${subtask.id}'),
                          tooltip: 'Edit ${subtask.title}',
                          onPressed: () => _editSubtask(subtask),
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.edit_outlined, size: 19),
                        ),
                        IconButton(
                          key: ValueKey('delete-subtask-${subtask.id}'),
                          tooltip: 'Delete ${subtask.title}',
                          onPressed: () => _deleteSubtask(subtask),
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.delete_outline, size: 19),
                        ),
                        ReorderableDelayedDragStartListener(
                          index: index,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(Icons.drag_handle_rounded),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SubtaskTitleDialog extends StatefulWidget {
  const _SubtaskTitleDialog({this.initialTitle});

  final String? initialTitle;

  @override
  State<_SubtaskTitleDialog> createState() => _SubtaskTitleDialogState();
}

class _SubtaskTitleDialogState extends State<_SubtaskTitleDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialTitle ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save(BuildContext context) {
    if (_formKey.currentState!.validate()) {
      Navigator.pop(context, _controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initialTitle == null ? 'Add subtask' : 'Edit subtask'),
    content: Form(
      key: _formKey,
      child: TextFormField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Subtask title'),
        validator: (value) => value == null || value.trim().isEmpty
            ? 'Enter a subtask title'
            : null,
        onFieldSubmitted: (_) => _save(context),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: () => _save(context), child: const Text('Save')),
    ],
  );
}
