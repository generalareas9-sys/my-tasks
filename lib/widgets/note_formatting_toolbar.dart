import 'package:material_ui/material_ui.dart';

String plainTextFromMarkup(String source) => source
    .split('\n')
    .map(
      (line) => line
          .replaceFirst(
            RegExp(r'^\[\[align:(left|center|right|justify)\]\]'),
            '',
          )
          .replaceFirst(RegExp(r'^#{1,3}\s+'), '')
          .replaceFirst(RegExp(r'^- \[([ xX])\] '), '[ ] ')
          .replaceFirst(RegExp(r'^- '), '* ')
          .replaceFirst(RegExp(r'^\d+\. '), '* ')
          .replaceAllMapped(
            RegExp(r'\[\[color:#[0-9A-Fa-f]{6}\|(.*?)\]\]'),
            (match) => match.group(1)!,
          )
          .replaceAllMapped(
            RegExp(r'\[\[size:\d+\|(.*?)\]\]'),
            (match) => match.group(1)!,
          )
          .replaceAllMapped(
            RegExp(r'\[([^\]]+)\]\([^)]+\)'),
            (match) => match.group(1)!,
          )
          .replaceAll('**', '')
          .replaceAll('~~', '')
          .replaceAll('*', '')
          .replaceAll('<u>', '')
          .replaceAll('</u>', ''),
    )
    .join('\n');

class NoteFormattingToolbar extends StatefulWidget {
  const NoteFormattingToolbar({
    required this.controller,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  State<NoteFormattingToolbar> createState() => _NoteFormattingToolbarState();
}

class _NoteFormattingToolbarState extends State<NoteFormattingToolbar> {
  static const _colors = <Color>[
    Color(0xFF7048D8),
    Color(0xFF3688C8),
    Color(0xFF36866B),
    Color(0xFFD18A24),
    Color(0xFFD65353),
  ];

  final List<TextEditingValue> _history = [];
  int _historyIndex = -1;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    _history.add(widget.controller.value);
    _historyIndex = 0;
    widget.controller.addListener(_recordChange);
  }

  @override
  void didUpdateWidget(covariant NoteFormattingToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_recordChange);
    _history
      ..clear()
      ..add(widget.controller.value);
    _historyIndex = 0;
    widget.controller.addListener(_recordChange);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_recordChange);
    super.dispose();
  }

  void _recordChange() {
    if (_applying) return;
    final value = widget.controller.value;
    if (_historyIndex >= 0 && _history[_historyIndex] == value) return;
    if (_historyIndex + 1 < _history.length) {
      _history.removeRange(_historyIndex + 1, _history.length);
    }
    _history.add(value);
    if (_history.length > 80) _history.removeAt(0);
    _historyIndex = _history.length - 1;
    if (mounted) setState(() {});
  }

  void _setValue(TextEditingValue value) {
    _applying = true;
    widget.controller.value = value;
    _applying = false;
    _recordChange();
    widget.onChanged(value.text);
  }

  void _wrap(String open, String close) {
    final value = widget.controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final start = selection.start;
    final end = selection.end;
    final selected = value.text.substring(start, end);
    final text = value.text.replaceRange(start, end, '$open$selected$close');
    final selectedStart = start + open.length;
    _setValue(
      TextEditingValue(
        text: text,
        selection: TextSelection(
          baseOffset: selectedStart,
          extentOffset: selectedStart + selected.length,
        ),
      ),
    );
  }

  void _prefixLine(String prefix) {
    final value = widget.controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final start = value.text.lastIndexOf('\n', selection.start - 1) + 1;
    final lineEndIndex = value.text.indexOf('\n', selection.end);
    final end = lineEndIndex < 0 ? value.text.length : lineEndIndex;
    final selectedLines = value.text.substring(start, end);
    final replacement = selectedLines
        .split('\n')
        .map((line) => '$prefix$line')
        .join('\n');
    final text = value.text.replaceRange(start, end, replacement);
    final offset = selection.baseOffset + prefix.length;
    _setValue(
      TextEditingValue(
        text: text,
        selection: TextSelection(
          baseOffset: offset,
          extentOffset: selection.extentOffset + prefix.length,
        ),
      ),
    );
  }

  void _align(String alignment) {
    final value = widget.controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final start = value.text.lastIndexOf('\n', selection.start - 1) + 1;
    final marker = '[[align:$alignment]]';
    final lineEnd = value.text.indexOf('\n', start);
    final previousEnd = lineEnd < 0 ? value.text.length : lineEnd;
    final currentLine = value.text.substring(start, previousEnd);
    final withoutMarker = currentLine.replaceFirst(
      RegExp(r'^\[\[align:(left|center|right|justify)\]\]'),
      '',
    );
    final text = value.text.replaceRange(
      start,
      previousEnd,
      '$marker$withoutMarker',
    );
    final delta = marker.length - (currentLine.length - withoutMarker.length);
    final offset = (selection.baseOffset + delta).clamp(0, text.length);
    _setValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: offset),
      ),
    );
  }

  Future<void> _insertLink() async {
    final selection = widget.controller.selection;
    final selectedText = selection.isValid && !selection.isCollapsed
        ? widget.controller.text.substring(selection.start, selection.end)
        : '';
    final result = await showDialog<({String label, String url})>(
      context: context,
      builder: (_) => _LinkPrompt(initialLabel: selectedText),
    );
    if (result == null) return;
    _wrap('[${result.label}](', ')');
    final value = widget.controller.value;
    final start = value.selection.start;
    final end = value.selection.end;
    final text = value.text.replaceRange(start, end, result.url);
    _setValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(
          offset: start + result.url.length + 1,
        ),
      ),
    );
  }

  void _restoreHistory(int index) {
    if (index < 0 || index >= _history.length) return;
    _historyIndex = index;
    _applying = true;
    widget.controller.value = _history[index];
    _applying = false;
    widget.onChanged(widget.controller.text);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 2,
    runSpacing: 0,
    children: [
      _ToolButton(
        tooltip: 'Undo',
        icon: Icons.undo_rounded,
        onPressed: _historyIndex > 0
            ? () => _restoreHistory(_historyIndex - 1)
            : null,
      ),
      _ToolButton(
        tooltip: 'Redo',
        icon: Icons.redo_rounded,
        onPressed: _historyIndex >= 0 && _historyIndex < _history.length - 1
            ? () => _restoreHistory(_historyIndex + 1)
            : null,
      ),
      const _ToolbarDivider(),
      _ToolButton(
        tooltip: 'Bold',
        icon: Icons.format_bold_rounded,
        onPressed: () => _wrap('**', '**'),
      ),
      _ToolButton(
        tooltip: 'Italic',
        icon: Icons.format_italic_rounded,
        onPressed: () => _wrap('*', '*'),
      ),
      _ToolButton(
        tooltip: 'Underline',
        icon: Icons.format_underlined_rounded,
        onPressed: () => _wrap('<u>', '</u>'),
      ),
      _ToolButton(
        tooltip: 'Strikethrough',
        icon: Icons.format_strikethrough_rounded,
        onPressed: () => _wrap('~~', '~~'),
      ),
      PopupMenuButton<String>(
        tooltip: 'Heading style',
        onSelected: (prefix) => _prefixLine(prefix),
        itemBuilder: (context) => const [
          PopupMenuItem(value: '# ', child: Text('Heading 1')),
          PopupMenuItem(value: '## ', child: Text('Heading 2')),
          PopupMenuItem(value: '### ', child: Text('Heading 3')),
        ],
        child: const _ToolIcon(icon: Icons.title_rounded),
      ),
      PopupMenuButton<String>(
        tooltip: 'Text color',
        onSelected: (hex) => _wrap('[[color:$hex|', ']]'),
        itemBuilder: (context) => [
          for (final color in _colors)
            PopupMenuItem(
              value: '#${color.toARGB32().toRadixString(16).substring(2)}',
              child: Row(
                children: [
                  Icon(Icons.circle, size: 18, color: color),
                  const SizedBox(width: 10),
                  Text('#${color.toARGB32().toRadixString(16).substring(2)}'),
                ],
              ),
            ),
        ],
        child: const _ToolIcon(icon: Icons.format_color_text_rounded),
      ),
      PopupMenuButton<int>(
        tooltip: 'Text size',
        onSelected: (size) => _wrap('[[size:$size|', ']]'),
        itemBuilder: (context) => const [
          PopupMenuItem(value: 14, child: Text('Small')),
          PopupMenuItem(value: 18, child: Text('Normal')),
          PopupMenuItem(value: 22, child: Text('Large')),
          PopupMenuItem(value: 28, child: Text('Extra large')),
        ],
        child: const _ToolIcon(icon: Icons.format_size_rounded),
      ),
      const _ToolbarDivider(),
      _ToolButton(
        tooltip: 'Bulleted list',
        icon: Icons.format_list_bulleted_rounded,
        onPressed: () => _prefixLine('- '),
      ),
      _ToolButton(
        tooltip: 'Numbered list',
        icon: Icons.format_list_numbered_rounded,
        onPressed: () => _prefixLine('1. '),
      ),
      _ToolButton(
        tooltip: 'Checklist',
        icon: Icons.checklist_rounded,
        onPressed: () => _prefixLine('- [ ] '),
      ),
      _ToolButton(
        tooltip: 'Insert link',
        icon: Icons.link_rounded,
        onPressed: _insertLink,
      ),
      PopupMenuButton<String>(
        tooltip: 'Paragraph alignment',
        onSelected: _align,
        itemBuilder: (context) => const [
          PopupMenuItem(value: 'left', child: Text('Align left')),
          PopupMenuItem(value: 'center', child: Text('Center')),
          PopupMenuItem(value: 'right', child: Text('Align right')),
          PopupMenuItem(value: 'justify', child: Text('Justify')),
        ],
        child: const _ToolIcon(icon: Icons.format_align_center_rounded),
      ),
    ],
  );
}

class NoteFormattedPreview extends StatelessWidget {
  const NoteFormattedPreview({
    required this.text,
    required this.textColor,
    required this.textSize,
    super.key,
  });

  final String text;
  final Color? textColor;
  final double textSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = text.split('\n');
    String alignment = 'left';
    final content = <Widget>[];
    for (final rawLine in lines) {
      final alignMatch = RegExp(r'^\[\[align:(left|center|right|justify)\]\]')
          .firstMatch(rawLine);
      if (alignMatch != null) {
        alignment = alignMatch.group(1)!;
      }
      final line = rawLine.replaceFirst(
        RegExp(r'^\[\[align:(left|center|right|justify)\]\]'),
        '',
      );
      if (line.isEmpty && alignMatch != null) continue;
      final heading = RegExp(r'^(#{1,3})\s+').firstMatch(line);
      final headingText = heading == null ? line : line.substring(heading.end);
      final check = RegExp(r'^- \[([ xX])\] (.*)$').firstMatch(headingText);
      final bullet = RegExp(r'^- (.*)$').firstMatch(headingText);
      final numbered = RegExp(r'^\d+\. (.*)$').firstMatch(headingText);
      final contentText =
          check?.group(2) ??
          bullet?.group(1) ??
          numbered?.group(1) ??
          headingText;
      final lineAlignment = switch (alignment) {
        'center' => TextAlign.center,
        'right' => TextAlign.right,
        'justify' => TextAlign.justify,
        _ => TextAlign.left,
      };
      final lineStyle = theme.textTheme.bodyMedium?.copyWith(
        fontSize: heading == null ? textSize : textSize + 4,
        fontWeight: heading == null ? FontWeight.normal : FontWeight.w800,
        color: textColor ?? theme.colorScheme.onSurface,
      );
      content.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (check != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6, top: 2),
                  child: Icon(
                    check.group(1)!.trim().isEmpty
                        ? Icons.check_box_outline_blank_rounded
                        : Icons.check_box_rounded,
                    size: 17,
                    color: theme.colorScheme.primary,
                  ),
                )
              else if (bullet != null || numbered != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    numbered == null
                        ? '•'
                        : '${numbered.group(0)!.split('.').first}.',
                    style: lineStyle,
                  ),
                ),
              Expanded(
                child: Text.rich(
                  _inlineSpan(contentText, lineStyle!, context),
                  textAlign: lineAlignment,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: content,
    );
  }

  TextSpan _inlineSpan(String text, TextStyle base, BuildContext context) {
    final pattern = RegExp(
      r'\*\*.*?\*\*|~~.*?~~|\*.*?\*|<u>.*?</u>|\[\[color:#[0-9A-Fa-f]{6}\|.*?\]\]|\[\[size:\d+\|.*?\]\]|\[[^\]]+\]\([^)]+\)',
    );
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      final value = match.group(0)!;
      var content = value;
      var style = base;
      if (value.startsWith('**')) {
        content = value.substring(2, value.length - 2);
        style = style.copyWith(fontWeight: FontWeight.w800);
      } else if (value.startsWith('~~')) {
        content = value.substring(2, value.length - 2);
        style = style.copyWith(decoration: TextDecoration.lineThrough);
      } else if (value.startsWith('*')) {
        content = value.substring(1, value.length - 1);
        style = style.copyWith(fontStyle: FontStyle.italic);
      } else if (value.startsWith('<u>')) {
        content = value.substring(3, value.length - 4);
        style = style.copyWith(decoration: TextDecoration.underline);
      } else if (value.startsWith('[[color:')) {
        final parts = value.substring(2, value.length - 2).split('|');
        content = parts.last;
        style = style.copyWith(
          color: Color(
            int.parse(parts.first.substring(7), radix: 16) | 0xFF000000,
          ),
        );
      } else if (value.startsWith('[[size:')) {
        final parts = value.substring(2, value.length - 2).split('|');
        content = parts.last;
        style = style.copyWith(
          fontSize: double.parse(parts.first.substring(5)),
        );
      } else if (value.startsWith('[')) {
        content = value.substring(1, value.indexOf(']'));
        style = style.copyWith(
          color: Theme.of(context).colorScheme.primary,
          decoration: TextDecoration.underline,
        );
      }
      spans.add(TextSpan(text: content, style: style));
      cursor = match.end;
    }
    if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor)));
    return TextSpan(style: base, children: spans);
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, size: 20),
  );
}

class _ToolIcon extends StatelessWidget {
  const _ToolIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 42, height: 42, child: Icon(icon, size: 20));
}

class _ToolbarDivider extends StatelessWidget {
  const _ToolbarDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 23,
    margin: const EdgeInsets.symmetric(horizontal: 5),
    color: Theme.of(context).colorScheme.outlineVariant,
  );
}

class _LinkPrompt extends StatefulWidget {
  const _LinkPrompt({required this.initialLabel});

  final String initialLabel;

  @override
  State<_LinkPrompt> createState() => _LinkPromptState();
}

class _LinkPromptState extends State<_LinkPrompt> {
  late final TextEditingController _labelController;
  final _urlController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(text: widget.initialLabel);
  }

  @override
  void dispose() {
    _labelController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Insert link'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _labelController,
          decoration: const InputDecoration(labelText: 'Link text'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _urlController,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'URL'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          final label = _labelController.text.trim();
          final url = _urlController.text.trim();
          final parsed = Uri.tryParse(url);
          if (label.isEmpty ||
              parsed == null ||
              !const {'http', 'https'}.contains(parsed.scheme)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Enter link text and a valid URL.')),
            );
            return;
          }
          Navigator.pop(context, (label: label, url: url));
        },
        child: const Text('Insert'),
      ),
    ],
  );
}
