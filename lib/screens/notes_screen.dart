import 'package:material_ui/material_ui.dart';

import '../models/note.dart';
import '../services/notes_controller.dart';
import '../widgets/section_title.dart';
import '../widgets/note_formatting_toolbar.dart';
import 'note_editor_screen.dart';

enum _NotesSort { newest, oldest, updated }

class NotesScreen extends StatefulWidget {
  const NotesScreen({required this.controller, super.key});

  final NotesController controller;

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _searchController = TextEditingController();
  String? _category;
  bool _showArchived = false;
  bool _pinnedOnly = false;
  _NotesSort _sort = _NotesSort.updated;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<NoteItem> _visibleNotes() {
    final query = _searchController.text.trim().toLowerCase();
    final notes = widget.controller.notes.where((note) {
      final matchesQuery =
          query.isEmpty ||
          note.title.toLowerCase().contains(query) ||
          note.content.toLowerCase().contains(query) ||
          note.tags.any((tag) => tag.toLowerCase().contains(query));
      return note.isArchived == _showArchived &&
          (!_pinnedOnly || note.isPinned) &&
          (_category == null || note.category == _category) &&
          matchesQuery;
    }).toList();
    notes.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return switch (_sort) {
        _NotesSort.newest => b.createdAt.compareTo(a.createdAt),
        _NotesSort.oldest => a.createdAt.compareTo(b.createdAt),
        _NotesSort.updated => b.updatedAt.compareTo(a.updatedAt),
      };
    });
    return notes;
  }

  Future<void> _openEditor([NoteItem? note]) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            NoteEditorScreen(controller: widget.controller, note: note),
      ),
    );
  }

  Future<void> _manageCategories() async {
    var newCategory = '';
    var fieldKeyVersion = 0;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Note folders'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.controller.categories.isNotEmpty)
                  SizedBox(
                    height: (widget.controller.categories.length * 64.0).clamp(
                      64.0,
                      200.0,
                    ),
                    child: ListView(
                      children: widget.controller.categories.map((category) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(category),
                          trailing: IconButton(
                            tooltip: 'Delete $category folder',
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () async {
                              await _runAction(
                                () =>
                                    widget.controller.deleteCategory(category),
                              );
                              if (_category == category) _category = null;
                              if (mounted) setState(() {});
                              setDialogState(() {});
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                TextField(
                  key: ValueKey('note-folder-name-$fieldKeyVersion'),
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'New folder',
                    hintText: 'e.g. Ideas',
                  ),
                  onChanged: (value) => newCategory = value,
                  onSubmitted: (_) =>
                      _addCategory(newCategory, setDialogState, () {
                        newCategory = '';
                        fieldKeyVersion++;
                      }),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
            FilledButton(
              onPressed: () => _addCategory(newCategory, setDialogState, () {
                newCategory = '';
                fieldKeyVersion++;
              }),
              child: const Text('Add folder'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addCategory(
    String value,
    StateSetter setDialogState,
    VoidCallback resetField,
  ) async {
    final category = value.trim();
    if (category.isEmpty) return;
    await _runAction(() => widget.controller.addCategory(category));
    setDialogState(resetField);
    if (mounted) setState(() {});
  }

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'My Tasks',
          context: ErrorDescription('while updating notes'),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update notes. $error')),
        );
      }
    }
  }

  Future<void> _deleteNote(NoteItem note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          Icons.delete_outline_rounded,
          color: Theme.of(context).colorScheme.error,
        ),
        title: const Text('Delete this note?'),
        content: Text(
          '“${note.title.trim().isEmpty ? 'Untitled note' : note.title.trim()}” '
          'will be permanently deleted.',
        ),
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
    await _runAction(() => widget.controller.deleteNote(note.id));
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final notes = _visibleNotes();
      final theme = Theme.of(context);
      return CustomScrollView(
        key: const PageStorageKey('notes'),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Row(
                  children: [
                    const Expanded(
                      child: SectionTitle(
                        'Your notes',
                        icon: Icons.sticky_note_2_rounded,
                      ),
                    ),
                    FilledButton.icon(
                      key: const ValueKey('new-note-button'),
                      onPressed: () => _openEditor(),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('New Note'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.controller.notes.where((note) => !note.isArchived).length} notes · '
                  '${widget.controller.categories.length} folders',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  key: const ValueKey('notes-search'),
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search notes by title, content, or tag',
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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('Pinned'),
                      selected: _pinnedOnly,
                      avatar: const Icon(Icons.push_pin_outlined, size: 17),
                      onSelected: (value) =>
                          setState(() => _pinnedOnly = value),
                    ),
                    FilterChip(
                      label: const Text('Archived'),
                      selected: _showArchived,
                      avatar: const Icon(Icons.archive_outlined, size: 17),
                      onSelected: (value) => setState(() {
                        _showArchived = value;
                        _pinnedOnly = false;
                      }),
                    ),
                    PopupMenuButton<_NotesSort>(
                      tooltip: 'Sort notes',
                      initialValue: _sort,
                      onSelected: (value) => setState(() => _sort = value),
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: _NotesSort.newest,
                          child: Text('Newest'),
                        ),
                        PopupMenuItem(
                          value: _NotesSort.oldest,
                          child: Text('Oldest'),
                        ),
                        PopupMenuItem(
                          value: _NotesSort.updated,
                          child: Text('Recently updated'),
                        ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.sort_rounded, size: 18),
                            SizedBox(width: 5),
                            Text('Sort'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FolderChip(
                              label: 'All folders',
                              selected: _category == null,
                              onTap: () => setState(() => _category = null),
                            ),
                            ...widget.controller.categories.map(
                              (category) => _FolderChip(
                                label: category,
                                selected: _category == category,
                                onTap: () =>
                                    setState(() => _category = category),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Manage note folders',
                      onPressed: _manageCategories,
                      icon: const Icon(Icons.create_new_folder_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${_showArchived ? 'Archived' : 'Notes'} · ${notes.length}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (notes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: _EmptyNotes(
                      isFiltered:
                          _searchController.text.isNotEmpty ||
                          _pinnedOnly ||
                          _category != null,
                      archived: _showArchived,
                      onCreate: () => _openEditor(),
                      onClear: () => setState(() {
                        _searchController.clear();
                        _category = null;
                        _pinnedOnly = false;
                      }),
                    ),
                  )
                else
                  const SizedBox(height: 14),
              ]),
            ),
          ),
          if (notes.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
              sliver: SliverGrid.builder(
                itemCount: notes.length,
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 390,
                  mainAxisExtent: 218,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemBuilder: (context, index) => _NoteCard(
                  note: notes[index],
                  onOpen: () => _openEditor(notes[index]),
                  onPin: () => _runAction(
                    () => widget.controller.setPinned(
                      notes[index],
                      !notes[index].isPinned,
                    ),
                  ),
                  onArchive: () => _runAction(
                    () => widget.controller.setArchived(
                      notes[index],
                      !notes[index].isArchived,
                    ),
                  ),
                  onDelete: () => _deleteNote(notes[index]),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _FolderChip extends StatelessWidget {
  const _FolderChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    ),
  );
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.onOpen,
    required this.onPin,
    required this.onArchive,
    required this.onDelete,
  });

  final NoteItem note;
  final VoidCallback onOpen;
  final VoidCallback onPin;
  final VoidCallback onArchive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = note.colorValue == null
        ? theme.colorScheme.primary
        : Color(note.colorValue!);
    return Card(
      clipBehavior: Clip.antiAlias,
      color: color.withValues(
        alpha: theme.brightness == Brightness.dark ? .16 : .10,
      ),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      note.title.trim().isEmpty ? 'Untitled note' : note.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (note.isPinned)
                    Icon(Icons.push_pin_rounded, size: 18, color: color),
                  PopupMenuButton<String>(
                    tooltip: 'Note actions',
                    padding: EdgeInsets.zero,
                    onSelected: (value) {
                      switch (value) {
                        case 'pin':
                          onPin();
                        case 'archive':
                          onArchive();
                        case 'delete':
                          onDelete();
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'pin',
                        child: Text(note.isPinned ? 'Unpin' : 'Pin to top'),
                      ),
                      PopupMenuItem(
                        value: 'archive',
                        child: Text(note.isArchived ? 'Restore' : 'Archive'),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete'),
                      ),
                    ],
                    icon: const Icon(Icons.more_vert_rounded),
                  ),
                ],
              ),
              if (note.content.trim().isNotEmpty)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      plainTextFromMarkup(note.content),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                const Spacer(),
              if (note.category != null || note.tags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Wrap(
                    spacing: 5,
                    runSpacing: 2,
                    children: [
                      if (note.category != null)
                        _SmallTag(label: note.category!, color: color),
                      ...note.tags
                          .take(2)
                          .map(
                            (tag) => _SmallTag(label: '#$tag', color: color),
                          ),
                      if (note.tags.length > 2)
                        _SmallTag(
                          label: '+${note.tags.length - 2}',
                          color: color,
                        ),
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Updated ${MaterialLocalizations.of(context).formatShortDate(note.updatedAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Icon(Icons.circle, size: 9, color: color),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallTag extends StatelessWidget {
  const _SmallTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
    ),
  );
}

class _EmptyNotes extends StatelessWidget {
  const _EmptyNotes({
    required this.isFiltered,
    required this.archived,
    required this.onCreate,
    required this.onClear,
  });

  final bool isFiltered;
  final bool archived;
  final VoidCallback onCreate;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            isFiltered
                ? Icons.search_off_rounded
                : archived
                ? Icons.archive_outlined
                : Icons.sticky_note_2_outlined,
            size: 40,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            isFiltered
                ? 'No matching notes'
                : archived
                ? 'No archived notes'
                : 'Your ideas belong here',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            isFiltered
                ? 'Try another search or clear the current filters.'
                : archived
                ? 'Archived notes will appear here.'
                : 'Capture a thought before it slips away.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: isFiltered ? onClear : onCreate,
            child: Text(isFiltered ? 'Clear filters' : 'Write a note'),
          ),
        ],
      ),
    ),
  );
}
