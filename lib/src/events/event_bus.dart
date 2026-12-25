import 'dart:async';

/// Base class for all story editor events.
abstract class EditorEvent {
  final DateTime timestamp;
  EditorEvent() : timestamp = DateTime.now();
}

/// Emitted when the story editor is initialized and ready.
class EditorReadyEvent extends EditorEvent {}

/// Emitted when media is loaded or added as background or asset.
class MediaAddedEvent extends EditorEvent {
  final String mediaId;
  final String mediaType;
  final String source;
  MediaAddedEvent({
    required this.mediaId,
    required this.mediaType,
    required this.source,
  });
}

/// Emitted when media is removed.
class MediaRemovedEvent extends EditorEvent {
  final String mediaId;
  MediaRemovedEvent({required this.mediaId});
}

/// Emitted when a story element is created and added to canvas.
class ElementCreatedEvent extends EditorEvent {
  final String elementId;
  final String elementType;
  ElementCreatedEvent({
    required this.elementId,
    required this.elementType,
  });
}

/// Emitted when a story element is selected.
class ElementSelectedEvent extends EditorEvent {
  final String? elementId;
  ElementSelectedEvent({this.elementId});
}

/// Emitted when an element's properties or transform is updated.
class ElementUpdatedEvent extends EditorEvent {
  final String elementId;
  final String property;
  ElementUpdatedEvent({
    required this.elementId,
    required this.property,
  });
}

/// Emitted when an element is removed/deleted from canvas.
class ElementDeletedEvent extends EditorEvent {
  final String elementId;
  ElementDeletedEvent({required this.elementId});
}

/// Emitted when active color filter changes.
class FilterChangedEvent extends EditorEvent {
  final String? filterId;
  FilterChangedEvent({this.filterId});
}

/// Emitted when active visual/particle effect changes.
class EffectChangedEvent extends EditorEvent {
  final String? effectId;
  EffectChangedEvent({this.effectId});
}

/// Emitted on undo or redo operations.
class HistoryChangedEvent extends EditorEvent {
  final bool canUndo;
  final bool canRedo;
  final String action;
  HistoryChangedEvent({
    required this.canUndo,
    required this.canRedo,
    required this.action,
  });
}

/// Emitted when camera starts or stops.
class CameraStateChangedEvent extends EditorEvent {
  final bool isRecording;
  final bool isFrontCamera;
  CameraStateChangedEvent({
    required this.isRecording,
    required this.isFrontCamera,
  });
}

/// Emitted when camera captures a photo or video.
class CameraCapturedEvent extends EditorEvent {
  final String mediaPath;
  final String mediaType;
  CameraCapturedEvent({
    required this.mediaPath,
    required this.mediaType,
  });
}

/// Emitted when export starts or finishes.
class ExportEvent extends EditorEvent {
  final String status; // 'started', 'progress', 'completed', 'failed'
  final double progress;
  final String? error;
  ExportEvent({
    required this.status,
    this.progress = 0.0,
    this.error,
  });
}

/// Emitted when a draft is saved or autosaved.
class DraftSavedEvent extends EditorEvent {
  final String draftId;
  final bool isAutosave;
  DraftSavedEvent({
    required this.draftId,
    this.isAutosave = false,
  });
}

/// Emitted when an addon is loaded, enabled, or disabled.
class AddonLifecycleEvent extends EditorEvent {
  final String addonId;
  final String state; // 'initialized', 'enabled', 'disabled', 'destroyed'
  AddonLifecycleEvent({
    required this.addonId,
    required this.state,
  });
}

/// Emitted when an editor tool is activated.
class ToolActivatedEvent extends EditorEvent {
  final String toolId;
  ToolActivatedEvent({required this.toolId});
}

/// Central typed event bus for the Story Editor platform.
class EventBus {
  static final EventBus _global = EventBus();
  static EventBus get global => _global;

  final StreamController<EditorEvent> _controller =
      StreamController<EditorEvent>.broadcast();

  /// Stream of all events.
  Stream<EditorEvent> get stream => _controller.stream;

  /// Subscribe to events of type [T].
  StreamSubscription<T> on<T extends EditorEvent>(void Function(T event) onData) {
    return _controller.stream.where((e) => e is T).cast<T>().listen(onData);
  }

  /// Emit an event to all subscribers.
  void emit(EditorEvent event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }

  /// Dispose the event bus.
  void dispose() {
    _controller.close();
  }
}
