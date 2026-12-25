import 'package:flutter/material.dart';
import '../core/controllers/story_editor_controller.dart';
import '../core/models/editor_layer.dart';
import '../core/models/media_source.dart';
import '../camera/camera_controller.dart';
import '../elements/element_registry.dart';
import '../events/event_bus.dart';
import '../history/editor_command.dart';
import '../media/media_asset.dart';

/// Permissions requested by an addon.
enum AddonPermission {
  editorRead,
  editorWrite,
  cameraControl,
  mediaAccess,
  uiRegister,
  networkAccess,
  storageAccess,
}

/// Abstract definition for an extensible Story Editor Addon / Plugin.
abstract class StoryEditorAddon {
  String get id;
  String get name;
  String get version;
  String get description;
  String get author => 'Third-Party';
  List<AddonPermission> get requestedPermissions => const [
        AddonPermission.editorRead,
        AddonPermission.editorWrite,
        AddonPermission.uiRegister,
      ];

  void initialize(AddonContext context);
  void destroy();
}

/// Context provided to an addon upon initialization.
class AddonContext {
  final EditorAPI editor;
  final CameraAPI camera;
  final MediaAPI media;
  final ElementsAPI elements;
  final HistoryAPI history;
  final UIAPI ui;
  final StorageAPI storage;
  final EventBus events;

  AddonContext({
    required this.editor,
    required this.camera,
    required this.media,
    required this.elements,
    required this.history,
    required this.ui,
    required this.storage,
    required this.events,
  });
}

/// Editor API exposed to addons.
class EditorAPI {
  final StoryEditorController _controller;

  EditorAPI(this._controller);

  List<EditorLayer> get layers => _controller.layers;
  String? get selectedLayerId => _controller.selectedLayerId;
  MediaSource? get background => _controller.state.background;

  void addElement(EditorLayer layer) => _controller.addLayer(layer);
  void updateElement(EditorLayer layer) => _controller.updateLayer(layer);
  void removeElement(String id) => _controller.removeLayer(id);
  void selectElement(String id) => _controller.selectLayer(id);
  void deselect() => _controller.deselect();
  void setBackground(MediaSource source) => _controller.setBackground(source);
}

/// Camera API exposed to addons.
class CameraAPI {
  final CameraController? _cameraController;

  CameraAPI(this._cameraController);

  Future<MediaAsset?> takePhoto() async => _cameraController?.takePhoto();
  Future<void> startRecording() async => _cameraController?.startRecording();
  Future<MediaAsset?> stopRecording() async => _cameraController?.stopRecording();
  Future<void> flipCamera() async => _cameraController?.flipCamera();
  Future<void> toggleFlash() async => _cameraController?.toggleFlash();
  Future<void> setZoom(double zoom) async => _cameraController?.setZoom(zoom);
}

/// Media API exposed to addons.
class MediaAPI {
  void importMedia(MediaAsset asset, StoryEditorController controller) {
    controller.setBackground(asset.toMediaSource());
  }
}

/// Elements Registry API exposed to addons.
class ElementsAPI {
  void registerElementRenderer(String type, ElementWidgetBuilder builder) {
    ElementRegistry.instance.register(type, builder);
  }

  void unregisterElementRenderer(String type) {
    ElementRegistry.instance.unregister(type);
  }
}

/// History API exposed to addons.
class HistoryAPI {
  final StoryEditorController _controller;

  HistoryAPI(this._controller);

  void executeCommand(EditorCommand command) {
    command.execute(_controller);
  }

  void undo() => _controller.undo();
  void redo() => _controller.redo();
}

/// Storage API for addons to persist private key-value settings.
class StorageAPI {
  final Map<String, dynamic> _store = {};

  void set(String key, dynamic value) => _store[key] = value;
  T? get<T>(String key) => _store[key] as T?;
  void remove(String key) => _store.remove(key);
}

/// UI API for addons to register buttons, bottom sheets, and notifications.
class UIAPI {
  final void Function(String slot, Widget widget)? _onRegisterSlot;
  final void Function(Widget widget)? _onShowBottomSheet;
  final void Function(String message)? _onShowToast;

  UIAPI({
    void Function(String slot, Widget widget)? onRegisterSlot,
    void Function(Widget widget)? onShowBottomSheet,
    void Function(String message)? onShowToast,
  })  : _onRegisterSlot = onRegisterSlot,
        _onShowBottomSheet = onShowBottomSheet,
        _onShowToast = onShowToast;

  void registerSlotWidget(String slot, Widget widget) {
    _onRegisterSlot?.call(slot, widget);
  }

  void showBottomSheet(Widget sheet) {
    _onShowBottomSheet?.call(sheet);
  }

  void showToast(String message) {
    _onShowToast?.call(message);
  }
}
