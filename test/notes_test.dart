import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/note.dart';
import 'package:my_first_app/services/notes_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'notes and folders persist and folder deletion unassigns notes',
    () async {
      final controller = NotesController();
      await controller.load();
      await controller.addCategory('Ideas');
      final createdAt = DateTime(2026, 12, 21, 8);
      final note = NoteItem(
        id: 'note-1',
        title: 'Weekend plans',
        content: 'Visit the gallery',
        createdAt: createdAt,
        updatedAt: createdAt,
        category: 'Ideas',
        colorValue: 0xFF4E9BE8,
        tags: const ['personal', 'weekend'],
        tables: const [
          NoteTable(
            id: 'table-1',
            columns: ['Place', 'Date'],
            rows: [
              ['Gallery', 'Saturday'],
            ],
          ),
        ],
      );
      await controller.saveNote(note);

      final restored = NotesController();
      await restored.load();
      expect(restored.categories, ['Ideas']);
      expect(restored.notes.single.title, 'Weekend plans');
      expect(restored.notes.single.content, 'Visit the gallery');
      expect(restored.notes.single.createdAt, createdAt);
      expect(restored.notes.single.colorValue, 0xFF4E9BE8);
      expect(restored.notes.single.tags, ['personal', 'weekend']);
      expect(restored.notes.single.tables.single.columns, ['Place', 'Date']);
      expect(restored.notes.single.tables.single.rows, [
        ['Gallery', 'Saturday'],
      ]);

      await restored.setPinned(restored.notes.single, true);
      await restored.setArchived(restored.notes.single, true);
      await restored.deleteCategory('Ideas');

      final afterFolderRemoval = NotesController();
      await afterFolderRemoval.load();
      expect(afterFolderRemoval.categories, isEmpty);
      expect(afterFolderRemoval.notes.single.isPinned, isTrue);
      expect(afterFolderRemoval.notes.single.isArchived, isTrue);
      expect(afterFolderRemoval.notes.single.category, isNull);

      await afterFolderRemoval.deleteNote('note-1');
      expect(afterFolderRemoval.notes, isEmpty);
    },
  );
}
