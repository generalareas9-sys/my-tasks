import 'package:material_ui/material_ui.dart';

import '../models/note.dart';

class NoteTableEditor extends StatefulWidget {
  const NoteTableEditor({
    required this.table,
    required this.onChanged,
    required this.onDelete,
    super.key,
  });

  final NoteTable table;
  final ValueChanged<NoteTable> onChanged;
  final VoidCallback onDelete;

  @override
  State<NoteTableEditor> createState() => _NoteTableEditorState();
}

class _NoteTableEditorState extends State<NoteTableEditor> {
  late List<TextEditingController> _headers;
  late List<List<TextEditingController>> _cells;
  final _searchController = TextEditingController();
  final Set<int> _selectedRows = {};
  int? _sortColumn;
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _headers = widget.table.columns
        .map((value) => TextEditingController(text: value))
        .toList();
    _cells = widget.table.rows
        .map(
          (row) =>
              row.map((value) => TextEditingController(text: value)).toList(),
        )
        .toList();
  }

  @override
  void dispose() {
    _disposeControllers();
    _searchController.dispose();
    super.dispose();
  }

  void _disposeControllers() {
    for (final header in _headers) {
      header.dispose();
    }
    for (final row in _cells) {
      for (final cell in row) {
        cell.dispose();
      }
    }
  }

  NoteTable get _value => NoteTable(
    id: widget.table.id,
    columns: List.unmodifiable(_headers.map((header) => header.text)),
    rows: List.unmodifiable(
      _cells.map(
        (row) => List<String>.unmodifiable(row.map((cell) => cell.text)),
      ),
    ),
  );

  void _emit() => widget.onChanged(_value);

  void _addRow() {
    setState(() {
      _cells.add(
        List.generate(_headers.length, (_) => TextEditingController()),
      );
    });
    _emit();
  }

  void _removeSelectedRows() {
    if (_selectedRows.isEmpty) return;
    setState(() {
      for (final index
          in _selectedRows.toList()..sort((a, b) => b.compareTo(a))) {
        _disposeRow(_cells.removeAt(index));
      }
      _selectedRows.clear();
    });
    _emit();
  }

  void _disposeRow(List<TextEditingController> row) {
    for (final cell in row) {
      cell.dispose();
    }
  }

  void _addColumn() {
    setState(() {
      _headers.add(
        TextEditingController(text: 'Column ${_headers.length + 1}'),
      );
      for (final row in _cells) {
        row.add(TextEditingController());
      }
    });
    _emit();
  }

  void _removeLastColumn() {
    if (_headers.length <= 1) return;
    setState(() {
      _headers.removeLast().dispose();
      for (final row in _cells) {
        row.removeLast().dispose();
      }
      _sortColumn = null;
    });
    _emit();
  }

  List<int> get _visibleRows {
    final query = _searchController.text.trim().toLowerCase();
    final indexes = [
      for (var index = 0; index < _cells.length; index++)
        if (query.isEmpty ||
            _cells[index].any(
              (cell) => cell.text.toLowerCase().contains(query),
            ))
          index,
    ];
    if (_sortColumn != null) {
      indexes.sort((a, b) {
        final compared = _cells[a][_sortColumn!].text.toLowerCase().compareTo(
          _cells[b][_sortColumn!].text.toLowerCase(),
        );
        return _sortAscending ? compared : -compared;
      });
    }
    return indexes;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visibleRows = _visibleRows;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Table',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete table',
                  onPressed: widget.onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search cells',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                horizontalMargin: 8,
                columnSpacing: 12,
                headingRowHeight: 60,
                dataRowMinHeight: 58,
                dataRowMaxHeight: 72,
                sortColumnIndex: _sortColumn,
                sortAscending: _sortAscending,
                columns: [
                  const DataColumn(label: Text('')),
                  for (var column = 0; column < _headers.length; column++)
                    DataColumn(
                      onSort: (_, ascending) => setState(() {
                        _sortColumn = column;
                        _sortAscending = ascending;
                      }),
                      label: SizedBox(
                        width: 150,
                        child: TextField(
                          key: ValueKey(
                            'note-table-${widget.table.id}-header-$column',
                          ),
                          controller: _headers[column],
                          onChanged: (_) => _emit(),
                          decoration: InputDecoration(
                            hintText: 'Column ${column + 1}',
                            isDense: true,
                            border: InputBorder.none,
                            suffixIcon: Icon(
                              _sortColumn == column
                                  ? _sortAscending
                                        ? Icons.arrow_upward_rounded
                                        : Icons.arrow_downward_rounded
                                  : Icons.swap_vert_rounded,
                              size: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
                rows: [
                  for (final rowIndex in visibleRows)
                    DataRow(
                      selected: _selectedRows.contains(rowIndex),
                      onSelectChanged: (selected) => setState(() {
                        if (selected == true) {
                          _selectedRows.add(rowIndex);
                        } else {
                          _selectedRows.remove(rowIndex);
                        }
                      }),
                      cells: [
                        DataCell(
                          Checkbox(
                            value: _selectedRows.contains(rowIndex),
                            onChanged: (selected) => setState(() {
                              if (selected == true) {
                                _selectedRows.add(rowIndex);
                              } else {
                                _selectedRows.remove(rowIndex);
                              }
                            }),
                          ),
                        ),
                        for (final cell in _cells[rowIndex])
                          DataCell(
                            SizedBox(
                              width: 150,
                              child: TextField(
                                key: ValueKey(
                                  'note-table-${widget.table.id}-cell-$rowIndex-${_cells[rowIndex].indexOf(cell)}',
                                ),
                                controller: cell,
                                onChanged: (_) => _emit(),
                                decoration: const InputDecoration(
                                  hintText: 'Enter value',
                                  isDense: true,
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: _addRow,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add row'),
                ),
                TextButton.icon(
                  onPressed: _addColumn,
                  icon: const Icon(Icons.view_column_outlined),
                  label: const Text('Add column'),
                ),
                TextButton.icon(
                  onPressed: _headers.length > 1 ? _removeLastColumn : null,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                  label: const Text('Remove column'),
                ),
                TextButton.icon(
                  onPressed: _selectedRows.isNotEmpty
                      ? _removeSelectedRows
                      : null,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text('Delete rows (${_selectedRows.length})'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
