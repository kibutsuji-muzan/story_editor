import 'dart:async';
import 'story_document.dart';
import '../events/event_bus.dart';

/// Draft and Autosave management service for Story Editor.
class DraftManager {
  static final DraftManager instance = DraftManager();

  final Map<String, StoryDocument> _drafts = {};
  List<StoryDocument>? _sortedCache;
  Timer? _autosaveDebouncer;
  StoryDocument? _latestDraft;

  StoryDocument? get latestDraft => _latestDraft;
  List<StoryDocument> get allDrafts {
    final cached = _sortedCache;
    if (cached != null) return cached;
    final list = _drafts.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _sortedCache = List.unmodifiable(list);
    return _sortedCache!;
  }

  /// Save a draft explicitly.
  Future<void> saveDraft(StoryDocument document) async {
    _autosaveDebouncer?.cancel();
    _drafts[document.id] = document;
    _sortedCache = null;
    _latestDraft = document;
    EventBus.global.emit(DraftSavedEvent(draftId: document.id, isAutosave: false));
  }

  /// Debounced autosave (e.g. 1000ms after user finishes editing).
  void autosave(StoryDocument document, {Duration debounce = const Duration(milliseconds: 1000)}) {
    _autosaveDebouncer?.cancel();
    _autosaveDebouncer = Timer(debounce, () {
      _drafts[document.id] = document;
      _sortedCache = null;
      _latestDraft = document;
      EventBus.global.emit(DraftSavedEvent(draftId: document.id, isAutosave: true));
    });
  }

  /// Cancel any pending autosave timer.
  void cancelAutosave() {
    _autosaveDebouncer?.cancel();
  }

  /// Retrieve a draft by ID.
  StoryDocument? getDraft(String id) => _drafts[id];

  /// Delete a draft.
  void deleteDraft(String id) {
    if (_drafts.remove(id) != null) {
      _sortedCache = null;
    }
    if (_latestDraft?.id == id) {
      _latestDraft = _drafts.isNotEmpty ? _drafts.values.first : null;
    }
  }

  /// Clear all drafts.
  void clearAll() {
    _drafts.clear();
    _sortedCache = null;
    _latestDraft = null;
  }
}
