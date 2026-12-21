import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/note.dart';

class NotesData {
  const NotesData({required this.notes, required this.categories});

  final List<NoteItem> notes;
  final List<String> categories;
}

abstract interface class NotesRepository {
  Future<NotesData> load();
  Future<void> save(NotesData data);
}

class SharedPreferencesNotesRepository implements NotesRepository {
  SharedPreferencesNotesRepository({this._preferences});

  static const notesKey = 'my_tasks_notes_v1';
  static const categoriesKey = 'my_tasks_note_categories_v1';

  SharedPreferences? _preferences;

  Future<SharedPreferences> get _store async =>
      _preferences ??= await SharedPreferences.getInstance();

  @override
  Future<NotesData> load() async {
    final preferences = await _store;
    final rawNotes = preferences.getString(notesKey);
    final rawCategories = preferences.getString(categoriesKey);
    final notes = rawNotes == null
        ? <NoteItem>[]
        : (jsonDecode(rawNotes) as List<dynamic>)
              .map((item) => NoteItem.fromJson(item as Map<String, dynamic>))
              .toList();
    final categories = rawCategories == null
        ? <String>[]
        : (jsonDecode(rawCategories) as List<dynamic>).cast<String>();
    return NotesData(
      notes: List.unmodifiable(notes),
      categories: List.unmodifiable(categories),
    );
  }

  @override
  Future<void> save(NotesData data) async {
    final preferences = await _store;
    final notesSaved = await preferences.setString(
      notesKey,
      jsonEncode(data.notes.map((note) => note.toJson()).toList()),
    );
    if (!notesSaved) throw StateError('Could not save notes.');
    final categoriesSaved = await preferences.setString(
      categoriesKey,
      jsonEncode(data.categories),
    );
    if (!categoriesSaved) throw StateError('Could not save note folders.');
  }
}
