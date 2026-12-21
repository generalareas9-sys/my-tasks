import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/note.dart';
import 'notes_repository.dart';

class NotesController extends ChangeNotifier {
  NotesController({NotesRepository? repository})
    : _repository = repository ?? SharedPreferencesNotesRepository();

  final NotesRepository _repository;
  final List<NoteItem> _notes = [];
  final List<String> _categories = [];
  Future<void> _saveTail = Future<void>.value();
  bool _isLoaded = false;

  List<NoteItem> get notes => List.unmodifiable(_notes);
  List<String> get categories => List.unmodifiable(_categories);
  bool get isLoaded => _isLoaded;

  Future<void> load() async {
    final data = await _repository.load();
    _notes
      ..clear()
      ..addAll(data.notes);
    _categories
      ..clear()
      ..addAll(data.categories);
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> reloadAfterBackupRestore() => load();

  Future<void> saveNote(NoteItem note) async {
    final index = _notes.indexWhere((item) => item.id == note.id);
    if (index < 0) {
      _notes.add(note);
    } else {
      _notes[index] = note;
    }
    notifyListeners();
    await _persist();
  }

  Future<void> deleteNote(String id) async {
    _notes.removeWhere((note) => note.id == id);
    notifyListeners();
    await _persist();
  }

  Future<void> setPinned(NoteItem note, bool pinned) async {
    await saveNote(note.copyWith(isPinned: pinned));
  }

  Future<void> setArchived(NoteItem note, bool archived) async {
    await saveNote(note.copyWith(isArchived: archived));
  }

  Future<void> addCategory(String value) async {
    final category = value.trim();
    if (category.isEmpty ||
        _categories.any(
          (existing) => existing.toLowerCase() == category.toLowerCase(),
        )) {
      return;
    }
    _categories.add(category);
    notifyListeners();
    await _persist();
  }

  Future<void> deleteCategory(String category) async {
    _categories.remove(category);
    for (var index = 0; index < _notes.length; index++) {
      if (_notes[index].category == category) {
        _notes[index] = _notes[index].copyWith(clearCategory: true);
      }
    }
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() {
    final data = NotesData(
      notes: List.unmodifiable(_notes),
      categories: List.unmodifiable(_categories),
    );
    final operation = _saveTail.then((_) => _repository.save(data));
    _saveTail = operation.catchError((Object error, StackTrace stackTrace) {});
    return operation;
  }
}
