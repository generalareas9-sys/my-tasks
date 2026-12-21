import 'package:material_ui/material_ui.dart';

@immutable
class NoteTable {
  const NoteTable({
    required this.id,
    required this.columns,
    required this.rows,
  });

  final String id;
  final List<String> columns;
  final List<List<String>> rows;

  Map<String, Object?> toJson() => {'id': id, 'columns': columns, 'rows': rows};

  factory NoteTable.fromJson(Map<String, dynamic> json) {
    final columns = json['columns'];
    final rows = json['rows'];
    if (json['id'] is! String ||
        (json['id'] as String).isEmpty ||
        columns is! List<dynamic> ||
        columns.isEmpty ||
        columns.any((column) => column is! String) ||
        rows is! List<dynamic> ||
        rows.any(
          (row) =>
              row is! List<dynamic> ||
              row.length != columns.length ||
              row.any((cell) => cell is! String),
        )) {
      throw const FormatException('A note table contains invalid fields.');
    }
    return NoteTable(
      id: json['id'] as String,
      columns: List.unmodifiable(columns.cast<String>()),
      rows: List.unmodifiable(
        rows.map((row) => List<String>.unmodifiable(row.cast<String>())),
      ),
    );
  }
}

@immutable
class NoteItem {
  const NoteItem({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.isPinned = false,
    this.isArchived = false,
    this.category,
    this.colorValue,
    this.tags = const [],
    this.tables = const [],
  });

  final String id;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isPinned;
  final bool isArchived;
  final String? category;
  final int? colorValue;
  final List<String> tags;
  final List<NoteTable> tables;

  NoteItem copyWith({
    String? title,
    String? content,
    DateTime? updatedAt,
    bool? isPinned,
    bool? isArchived,
    String? category,
    bool clearCategory = false,
    int? colorValue,
    bool clearColorValue = false,
    List<String>? tags,
    List<NoteTable>? tables,
  }) => NoteItem(
    id: id,
    title: title ?? this.title,
    content: content ?? this.content,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    isPinned: isPinned ?? this.isPinned,
    isArchived: isArchived ?? this.isArchived,
    category: clearCategory ? null : category ?? this.category,
    colorValue: clearColorValue ? null : colorValue ?? this.colorValue,
    tags: List.unmodifiable(tags ?? this.tags),
    tables: List.unmodifiable(tables ?? this.tables),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'isPinned': isPinned,
    'isArchived': isArchived,
    'category': category,
    'colorValue': colorValue,
    'tags': tags,
    'tables': tables.map((table) => table.toJson()).toList(),
  };

  factory NoteItem.fromJson(Map<String, dynamic> json) {
    final tags = json['tags'];
    final tables = json['tables'];
    if (json['id'] is! String ||
        (json['id'] as String).isEmpty ||
        json['title'] is! String ||
        json['content'] is! String ||
        json['createdAt'] is! String ||
        json['updatedAt'] is! String ||
        (json['isPinned'] != null && json['isPinned'] is! bool) ||
        (json['isArchived'] != null && json['isArchived'] is! bool) ||
        (json['category'] != null && json['category'] is! String) ||
        (json['colorValue'] != null && json['colorValue'] is! int) ||
        (tags != null &&
            (tags is! List<dynamic> || tags.any((tag) => tag is! String))) ||
        (tables != null &&
            (tables is! List<dynamic> ||
                tables.any((table) => table is! Map<String, dynamic>)))) {
      throw const FormatException('A note contains invalid fields.');
    }
    return NoteItem(
      id: json['id'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      isPinned: json['isPinned'] as bool? ?? false,
      isArchived: json['isArchived'] as bool? ?? false,
      category: json['category'] as String?,
      colorValue: json['colorValue'] as int?,
      tags: List.unmodifiable(
        (tags as List<dynamic>? ?? const []).cast<String>(),
      ),
      tables: List.unmodifiable(
        (tables as List<dynamic>? ?? const []).map(
          (table) => NoteTable.fromJson(table as Map<String, dynamic>),
        ),
      ),
    );
  }
}
