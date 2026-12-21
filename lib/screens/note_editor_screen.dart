import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/note.dart';
import '../services/notes_controller.dart';
import '../widgets/note_formatting_toolbar.dart';
import '../widgets/note_table_editor.dart';

class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({required this.controller, this.note, super.key});

  final NotesController controller;
  final NoteItem? note;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  static const _colors = <Color>[
    Color(0xFF9A72FF),
    Color(0xFF4E9BE8),
    Color(0xFF46A887),
    Color(0xFFE0A33B),
    Color(0xFFE27672),
    Color(0xFFCC6BC0),
  ];

  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late final TextEditingController _tagsController;
  late final DateTime _createdAt;
  late DateTime _updatedAt;
  late final String _id;
  Timer? _autoSaveTimer;
  String? _category;
  int? _colorValue;
  bool _isPinned = false;
  bool _isArchived = false;
  bool _isSaving = false;
  bool _hasSaved = false;
  bool _isPreviewing = false;
  late List<NoteTable> _tables;

  @override
  void initState() {
    super.initState();
    final note = widget.note;
    _titleController = TextEditingController(text: note?.title ?? '');
    _contentController = TextEditingController(text: note?.content ?? '');
    _tagsController = TextEditingController(text: note?.tags.join(', ') ?? '');
    _createdAt = note?.createdAt ?? DateTime.now();
    _updatedAt = note?.updatedAt ?? _createdAt;
    _id = note?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
    _category = note?.category;
    _colorValue = note?.colorValue;
    _isPinned = note?.isPinned ?? false;
    _isArchived = note?.isArchived ?? false;
    _hasSaved = note != null;
    _tables = List.of(note?.tables ?? const []);
  }

  @override
  void dispose() {
    final hasPendingSave = _autoSaveTimer?.isActive ?? false;
    _autoSaveTimer?.cancel();
    if (hasPendingSave && (_hasContent || _hasSaved)) {
      final note = _draft(DateTime.now());
      unawaited(
        widget.controller.saveNote(note).catchError((
          Object error,
          StackTrace stackTrace,
        ) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'My Tasks',
              context: ErrorDescription('while saving a note on exit'),
            ),
          );
        }),
      );
    }
    _titleController.dispose();
    _contentController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  bool get _hasContent =>
      _titleController.text.trim().isNotEmpty ||
      _contentController.text.trim().isNotEmpty ||
      _tables.isNotEmpty;

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    if (!_hasContent && !_hasSaved) return;
    _autoSaveTimer = Timer(
      const Duration(milliseconds: 450),
      () => _saveDraft(),
    );
  }

  List<String> get _tags => _tagsController.text
      .split(',')
      .map((tag) => tag.trim().replaceFirst(RegExp(r'^#'), ''))
      .where((tag) => tag.isNotEmpty)
      .toSet()
      .toList();

  Future<bool> _saveDraft({bool manual = false}) async {
    _autoSaveTimer?.cancel();
    if (_isSaving) {
      _scheduleAutoSave();
      return false;
    }
    if (!_hasContent && !_hasSaved) {
      if (manual) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Add a title or some text to save.')),
        );
      }
      return false;
    }
    setState(() => _isSaving = true);
    final note = _draft(DateTime.now());
    try {
      await widget.controller.saveNote(note);
      _hasSaved = true;
      _updatedAt = note.updatedAt;
      if (mounted) setState(() {});
      if (mounted && manual) Navigator.of(context).pop();
      return true;
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'My Tasks',
          context: ErrorDescription('while saving a note'),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save this note. $error')),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  NoteItem _draft(DateTime updatedAt) => NoteItem(
    id: _id,
    title: _titleController.text.trim(),
    content: _contentController.text,
    createdAt: _createdAt,
    updatedAt: updatedAt,
    isPinned: _isPinned,
    isArchived: _isArchived,
    category: _category,
    colorValue: _colorValue,
    tags: List.unmodifiable(_tags),
    tables: List.unmodifiable(_tables),
  );

  String _dateLabel(BuildContext context, DateTime date) =>
      MaterialLocalizations.of(context).formatMediumDate(date);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categories = widget.controller.categories;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to notes',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(widget.note == null ? 'New note' : 'Edit note'),
        actions: [
          IconButton(
            tooltip: _isPreviewing ? 'Edit note' : 'Preview formatting',
            onPressed: () => setState(() => _isPreviewing = !_isPreviewing),
            icon: Icon(
              _isPreviewing ? Icons.edit_outlined : Icons.visibility_outlined,
            ),
          ),
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            TextButton.icon(
              key: const ValueKey('save-note-button'),
              onPressed: () => _saveDraft(manual: true),
              icon: const Icon(Icons.check_rounded),
              label: const Text('Save'),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth > 800 ? 760.0 : 680.0;
            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: maxWidth,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
                  children: [
                    Text(
                      'Created ${_dateLabel(context, _createdAt)}'
                      ' · Updated ${_dateLabel(context, _updatedAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('note-title'),
                      controller: _titleController,
                      onChanged: (_) => setState(_scheduleAutoSave),
                      textCapitalization: TextCapitalization.sentences,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Note title',
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                    if (_isPreviewing)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: NoteFormattedPreview(
                          text: _contentController.text,
                          textColor: theme.colorScheme.onSurface,
                          textSize: theme.textTheme.bodyLarge?.fontSize ?? 16,
                        ),
                      )
                    else ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: NoteFormattingToolbar(
                            key: const ValueKey('note-formatting-toolbar'),
                            controller: _contentController,
                            onChanged: (_) => _scheduleAutoSave(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey('note-content'),
                        controller: _contentController,
                        onChanged: (_) => _scheduleAutoSave(),
                        minLines: 12,
                        maxLines: null,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Start writing...',
                          helperText: 'Formatting is saved with the note. Use Preview to see the result.',
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Tables',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          key: const ValueKey('add-note-table'),
                          onPressed: () => setState(() {
                            _tables = [
                              ..._tables,
                              NoteTable(
                                id: DateTime.now().microsecondsSinceEpoch
                                    .toString(),
                                columns: const ['Column 1', 'Column 2'],
                                rows: const [
                                  ['', ''],
                                ],
                              ),
                            ];
                            _scheduleAutoSave();
                          }),
                          icon: const Icon(Icons.table_chart_outlined),
                          label: const Text('Add table'),
                        ),
                      ],
                    ),
                    if (_tables.isEmpty)
                      Text(
                        'Add a table when you need rows and columns.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    for (final table in _tables) ...[
                      const SizedBox(height: 8),
                      NoteTableEditor(
                        key: ValueKey(table.id),
                        table: table,
                        onChanged: (updated) {
                          final index = _tables.indexWhere(
                            (item) => item.id == updated.id,
                          );
                          if (index >= 0) _tables[index] = updated;
                          _scheduleAutoSave();
                        },
                        onDelete: () => _deleteTable(table),
                      ),
                    ],
                    const Divider(height: 28),
                    Text(
                      'Organize',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      key: ValueKey('note-category-${categories.length}'),
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Folder',
                        prefixIcon: Icon(Icons.folder_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('No folder'),
                        ),
                        ...categories.map(
                          (category) => DropdownMenuItem<String?>(
                            value: category,
                            child: Text(category),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => _category = value);
                        _scheduleAutoSave();
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('note-tags'),
                      controller: _tagsController,
                      onChanged: (_) => _scheduleAutoSave(),
                      decoration: const InputDecoration(
                        labelText: 'Tags',
                        hintText: 'Ideas, planning, personal',
                        prefixIcon: Icon(Icons.sell_outlined),
                        helperText: 'Separate tags with commas',
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Note color',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      children: [
                        _ColorChoice(
                          color: null,
                          selected: _colorValue == null,
                          onTap: () => setState(() {
                            _colorValue = null;
                            _scheduleAutoSave();
                          }),
                        ),
                        ..._colors.map(
                          (color) => _ColorChoice(
                            color: color,
                            selected: _colorValue == color.toARGB32(),
                            onTap: () => setState(() {
                              _colorValue = color.toARGB32();
                              _scheduleAutoSave();
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Pin to top'),
                      secondary: const Icon(Icons.push_pin_outlined),
                      value: _isPinned,
                      onChanged: (value) {
                        setState(() => _isPinned = value);
                        _scheduleAutoSave();
                      },
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Archive note'),
                      secondary: const Icon(Icons.archive_outlined),
                      value: _isArchived,
                      onChanged: (value) {
                        setState(() => _isArchived = value);
                        _scheduleAutoSave();
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _deleteTable(NoteTable table) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete table?'),
        content: const Text('The table and its values will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _tables.removeWhere((item) => item.id == table.id);
      _scheduleAutoSave();
    });
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color ?? theme.colorScheme.surfaceContainerHigh,
          border: Border.all(
            color: selected ? theme.colorScheme.onSurface : Colors.transparent,
            width: selected ? 2 : 1,
          ),
        ),
        child: color == null
            ? Icon(
                Icons.format_color_reset_rounded,
                size: 19,
                color: theme.colorScheme.onSurfaceVariant,
              )
            : selected
            ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
            : null,
      ),
    );
  }
}
