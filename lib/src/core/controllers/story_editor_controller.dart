import 'package:flutter/widgets.dart';
import 'package:story_editor/src/core/models/media_source.dart';
import '../models/editor_layer.dart';
import '../models/editor_state.dart';
import '../models/config.dart';
import 'history_controller.dart';
import 'selection_controller.dart';
import 'trash_can_controller.dart';
import '../../events/event_bus.dart';
import '../../document/draft_manager.dart';
import '../../document/story_document.dart';
import '../../features/effects/effects_engine.dart';
import '../../features/filters/filter_pipeline.dart';
import '../../plugins/plugin_registry.dart';

class StoryEditorController extends ChangeNotifier {
  final HistoryController _history = HistoryController();
  final SelectionController _selection = SelectionController();
  final TrashCanController _trashCan = TrashCanController();
  EditorState _state;
  // O(1) layer index map maintained alongside _state.layers to avoid O(n) scans per frame.
  final Map<String, int> _layerIndexById = {};
  final bool enableAutosave;
  String? _activeFilterId;
  double _filterIntensity = 1.0;
  String? _activeEffectId;
  bool _isSafeZonesVisible = false;
  bool _isOverlayActive = false;
  String? _editingLayerId;

  StoryEditorController({EditorState? initialState, this.enableAutosave = false})
      : _state = initialState ?? const EditorState() {
    _rebuildLayerIndex();
    _history.pushState(_state);
    _trashCan.addListener(notifyListeners);
  }

  void _rebuildLayerIndex() {
    _layerIndexById.clear();
    final layers = _state.layers;
    for (int i = 0; i < layers.length; i++) {
      _layerIndexById[layers[i].id] = i;
    }
  }

  EditorState get state => _state;
  List<EditorLayer> get layers => _state.layers;
  String? get selectedLayerId => _selection.selectedLayerId;
  bool get hasSelection => _selection.hasSelection;
  HistoryController get history => _history;
  TrashCanController get trashCan => _trashCan;
  String? get activeFilterId => _activeFilterId;
  double get filterIntensity => _filterIntensity;
  String? get activeEffectId => _activeEffectId;
  bool get isSafeZonesVisible => _isSafeZonesVisible;
  bool get isOverlayActive => _isOverlayActive;
  String? get editingLayerId => _editingLayerId;

  /// O(1) lookup by layer ID.
  EditorLayer? layerById(String id) {
    final idx = _layerIndexById[id];
    if (idx == null || idx >= _state.layers.length) return null;
    return _state.layers[idx];
  }

  EditorLayer? get selectedLayer {
    final id = _selection.selectedLayerId;
    return id == null ? null : layerById(id);
  }

  bool get canAddLayer =>
      _state.layers.length < StoryEditorConfig.instance.maxLayersCount;

  void addLayer(EditorLayer layer) {
    if (!canAddLayer) return;
    final updatedLayers = List<EditorLayer>.from(_state.layers)..add(layer);
    _layerIndexById[layer.id] = updatedLayers.length - 1;
    _updateState(_state.copyWith(layers: updatedLayers));
    _selection.selectLayer(layer.id);
    EventBus.global.emit(
      ElementCreatedEvent(elementId: layer.id, elementType: layer.runtimeType.toString()),
    );
    _triggerAutosave();
    notifyListeners();
  }

  void addLayerWithoutHistory(EditorLayer layer) {
    if (!canAddLayer) return;
    final updatedLayers = List<EditorLayer>.from(_state.layers)..add(layer);
    _layerIndexById[layer.id] = updatedLayers.length - 1;
    _state = _state.copyWith(layers: updatedLayers);
    _selection.selectLayer(layer.id);
    _triggerAutosave();
    notifyListeners();
  }

  void updateLayer(EditorLayer layer) {
    final idx = _layerIndexById[layer.id];
    if (idx == null) return;
    final updatedLayers = List<EditorLayer>.from(_state.layers)..[idx] = layer;
    _updateState(_state.copyWith(layers: updatedLayers));
    EventBus.global.emit(ElementUpdatedEvent(elementId: layer.id, property: 'data'));
    _triggerAutosave();
    notifyListeners();
  }

  void updateLayerWithoutHistory(EditorLayer layer) {
    final idx = _layerIndexById[layer.id];
    if (idx == null) return;
    final updatedLayers = List<EditorLayer>.from(_state.layers)..[idx] = layer;
    _state = _state.copyWith(layers: updatedLayers);
    _triggerAutosave();
    notifyListeners();
  }

  void removeLayer(String id) {
    final idx = _layerIndexById.remove(id);
    if (idx == null) return;
    final updatedLayers = List<EditorLayer>.from(_state.layers)..removeAt(idx);
    // Only shift indices after the removed slot.
    for (int i = idx; i < updatedLayers.length; i++) {
      _layerIndexById[updatedLayers[i].id] = i;
    }
    if (_selection.selectedLayerId == id) {
      _selection.deselect();
    }
    _updateState(_state.copyWith(layers: updatedLayers));
    EventBus.global.emit(ElementDeletedEvent(elementId: id));
    _triggerAutosave();
    notifyListeners();
  }

  void duplicateLayer(String id) {
    final original = layerById(id);
    if (original == null) return;
    final duplicated = original.copyWith(
      id: '${original.id}_copy_${DateTime.now().millisecondsSinceEpoch}',
    );
    addLayer(duplicated);
  }

  /// Moves a layer from [oldIndex] to post-removal [newIndex] (matches `ReorderableListView.onReorderItem`).
  void reorderLayer(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _state.layers.length) return;
    final clamped = newIndex.clamp(0, _state.layers.length - 1);
    if (oldIndex == clamped) return;
    final updated = List<EditorLayer>.from(_state.layers);
    final item = updated.removeAt(oldIndex);
    updated.insert(clamped, item);
    _state = _state.copyWith(layers: updated);
    _rebuildLayerIndex();
    _history.pushState(_state);
    _triggerAutosave();
    notifyListeners();
  }

  /// O(1) index lookup transform update for smooth 60–120fps drag/pinch/rotate.
  void updateLayerTransform(String id, Matrix4 matrix) {
    final idx = _layerIndexById[id];
    if (idx == null) return;
    final current = _state.layers[idx];
    final updatedLayers = List<EditorLayer>.from(_state.layers)
      ..[idx] = current.copyWith(transform: current.transform.copyWith(matrix: matrix));
    _state = _state.copyWith(layers: updatedLayers);
    notifyListeners();
  }

  void commitTransformHistory() {
    _history.pushState(_state);
    _triggerAutosave();
  }

  void selectLayer(String id) {
    if (_selection.selectedLayerId == id) return;
    _selection.selectLayer(id);
    EventBus.global.emit(ElementSelectedEvent(elementId: id));
    notifyListeners();
  }

  /// Brings [id] to the top of the z-order (end of [layers]) in O(1) lookup.
  void bringLayerToFront(String id, {bool select = false}) {
    final idx = _layerIndexById[id];
    if (idx == null) return;

    bool changed = false;
    if (idx < _state.layers.length - 1) {
      final updated = List<EditorLayer>.from(_state.layers);
      final item = updated.removeAt(idx);
      updated.add(item);
      _state = _state.copyWith(layers: updated);
      for (int i = idx; i < updated.length; i++) {
        _layerIndexById[updated[i].id] = i;
      }
      _history.pushState(_state);
      _triggerAutosave();
      changed = true;
    }

    if (select && _selection.selectedLayerId != id) {
      _selection.selectLayer(id);
      EventBus.global.emit(ElementSelectedEvent(elementId: id));
      changed = true;
    }

    if (changed) notifyListeners();
  }

  void deselect() {
    _selection.deselect();
    EventBus.global.emit(ElementSelectedEvent(elementId: null));
    notifyListeners();
  }

  void setFilter(String? filterId) {
    _activeFilterId = filterId;
    EventBus.global.emit(FilterChangedEvent(filterId: filterId));
    _triggerAutosave();
    notifyListeners();
  }

  void setFilterIntensity(double value) {
    _filterIntensity = value.clamp(0.0, 1.0);
    _triggerAutosave();
    notifyListeners();
  }

  void setEffect(String? effectId) {
    _activeEffectId = effectId;
    EventBus.global.emit(EffectChangedEvent(effectId: effectId));
    _triggerAutosave();
    notifyListeners();
  }

  /// Cycles through registered effects in order (`+1` next, `-1` previous) with wrap-around.
  StoryEffect? cycleEffect(int step) {
    final effects = EffectsEngine.instance.allEffects;
    if (effects.isEmpty) return null;
    final currentIdx = _activeEffectId == null
        ? 0
        : effects.indexWhere((e) => e.id == _activeEffectId);
    final baseIdx = currentIdx < 0 ? 0 : currentIdx;
    final nextIdx = (baseIdx + step) % effects.length;
    final wrappedIdx = nextIdx < 0 ? nextIdx + effects.length : nextIdx;
    final next = effects[wrappedIdx];
    setEffect(next.id == 'none' ? null : next.id);
    return next;
  }

  /// Unified swipe order combining color filters and visual effects:
  /// Original -> Filters (excluding normal) -> Effects (excluding none).
  List<({bool isFilter, String id, String name})> get swipeLooks {
    final items = <({bool isFilter, String id, String name})>[
      (isFilter: true, id: 'normal', name: 'Original'),
    ];
    for (final f in FilterPipeline.instance.allFilters) {
      if (f.id != 'normal') {
        items.add((isFilter: true, id: f.id, name: f.name));
      }
    }
    for (final e in EffectsEngine.instance.allEffects) {
      if (e.id != 'none') {
        items.add((isFilter: false, id: e.id, name: e.name));
      }
    }
    return items;
  }

  int get currentSwipeLookIndex {
    final items = swipeLooks;
    if (_activeEffectId != null) {
      final idx = items.indexWhere((i) => !i.isFilter && i.id == _activeEffectId);
      if (idx >= 0) return idx;
    }
    if (_activeFilterId != null) {
      final idx = items.indexWhere((i) => i.isFilter && i.id == _activeFilterId);
      if (idx >= 0) return idx;
    }
    return 0;
  }

  ({bool isFilter, String id, String name}) peekSwipeLook(int step) {
    final items = swipeLooks;
    final nextIdx = (currentSwipeLookIndex + step) % items.length;
    return items[nextIdx < 0 ? nextIdx + items.length : nextIdx];
  }

  /// Applies the next/previous filter or effect in unified swipe order.
  ({bool isFilter, String id, String name}) cycleSwipeLook(int step) {
    final target = peekSwipeLook(step);
    if (target.isFilter) {
      _activeEffectId = null;
      _activeFilterId = target.id == 'normal' ? null : target.id;
      EventBus.global.emit(FilterChangedEvent(filterId: _activeFilterId));
      EventBus.global.emit(EffectChangedEvent(effectId: null));
    } else {
      _activeFilterId = null;
      _activeEffectId = target.id;
      EventBus.global.emit(FilterChangedEvent(filterId: null));
      EventBus.global.emit(EffectChangedEvent(effectId: _activeEffectId));
    }
    _triggerAutosave();
    notifyListeners();
    return target;
  }

  /// Marks a self-contained overlay (Text, Draw, Sheets) active so behind-layer HUD chrome hides cleanly.
  void setOverlayActive(bool active, {String? editingLayerId}) {
    final nextEditId = active ? editingLayerId : null;
    if (_isOverlayActive == active && _editingLayerId == nextEditId) return;
    _isOverlayActive = active;
    _editingLayerId = nextEditId;
    notifyListeners();
  }

  void toggleSafeZones() {
    _isSafeZonesVisible = !_isSafeZonesVisible;
    notifyListeners();
  }

  void setTaggedProduct(int productId) {
    _updateState(_state.copyWith(taggedProductId: productId));
    notifyListeners();
  }

  void setBackground(MediaSource source) {
    _updateState(_state.copyWith(background: source));
    EventBus.global.emit(MediaAddedEvent(
      mediaId: source.toString(),
      mediaType: source.type.name,
      source: 'background',
    ));
    _triggerAutosave();
    notifyListeners();
  }

  void loadState(EditorState state) {
    _history.clear();
    _selection.deselect();
    _state = state;
    _rebuildLayerIndex();
    _history.pushState(_state);
    notifyListeners();
  }

  void loadDocument(StoryDocument doc, {PluginRegistry? pluginRegistry}) {
    _activeFilterId = doc.filterId;
    _activeEffectId = doc.effectId;
    MediaSource? bg;
    if (doc.backgroundMedia != null) {
      bg = doc.backgroundMedia!.toMediaSource();
    } else if (doc.backgroundGradient != null && doc.backgroundGradient!.length >= 2) {
      final hex = doc.backgroundGradient!
          .map((c) => c.toRadixString(16).padLeft(8, '0'))
          .join(',');
      bg = NetworkMediaSource('gradient://$hex', type: MediaType.image);
    }
    final activeRegistry = pluginRegistry ?? PluginRegistry.instance;
    final loadedLayers = <EditorLayer>[];
    for (final elemJson in doc.elements) {
      final layer = activeRegistry.fromJson(elemJson);
      if (layer != null) loadedLayers.add(layer);
    }
    loadState(EditorState(layers: loadedLayers, background: bg));
  }

  void undo() {
    final previousState = _history.undo();
    if (previousState != null) {
      _state = previousState;
      _rebuildLayerIndex();
      _selection.deselect();
      notifyListeners();
    }
  }

  void redo() {
    final nextState = _history.redo();
    if (nextState != null) {
      _state = nextState;
      _rebuildLayerIndex();
      _selection.deselect();
      notifyListeners();
    }
  }

  void _updateState(EditorState newState) {
    _state = newState;
    _history.pushState(_state);
  }

  void _triggerAutosave() {
    if (!enableAutosave) return;
    final doc = StoryDocument(
      id: 'autosave_${DateTime.now().millisecondsSinceEpoch}',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      filterId: _activeFilterId,
      effectId: _activeEffectId,
      elements: _state.layers.map((l) => l.toJson()).toList(),
    );
    DraftManager.instance.autosave(doc);
  }

  @override
  void dispose() {
    DraftManager.instance.cancelAutosave();
    _trashCan.removeListener(notifyListeners);
    _trashCan.dispose();
    super.dispose();
  }
}
