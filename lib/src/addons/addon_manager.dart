import 'package:flutter/widgets.dart';
import 'addon_api.dart';
import '../core/controllers/story_editor_controller.dart';
import '../camera/camera_controller.dart';
import '../events/event_bus.dart';
import '../ui/slots/ui_slot_system.dart';

/// Central manager orchestrating addon discovery, sandboxed lifecycle, and permissions.
class AddonManager extends ChangeNotifier {
  static final AddonManager instance = AddonManager();

  final Map<String, StoryEditorAddon> _addons = {};
  final Set<String> _enabledAddonIds = {};
  final Set<String> _initializedAddonIds = {};
  final Map<String, String> _addonErrors = {};

  List<StoryEditorAddon> get allAddons => _addons.values.toList();
  List<StoryEditorAddon> get enabledAddons =>
      _addons.values.where((a) => _enabledAddonIds.contains(a.id)).toList();

  /// O(1) active count (avoids scanning all addons on every UI rebuild).
  int get enabledCount => _enabledAddonIds.length;

  bool isEnabled(String id) => _enabledAddonIds.contains(id);
  String? getError(String id) => _addonErrors[id];

  /// Register an addon.
  void register(StoryEditorAddon addon, {bool autoEnable = false}) {
    _addons[addon.id] = addon;
    if (autoEnable) {
      _enabledAddonIds.add(addon.id);
    }
    notifyListeners();
  }

  /// Unregister and tear down an addon.
  void unregister(String id) {
    if (_enabledAddonIds.contains(id)) {
      disable(id);
    }
    _addons.remove(id);
    _addonErrors.remove(id);
    notifyListeners();
  }

  /// Enable and initialize an addon within a protective sandbox.
  void enable(
    String id, {
    required StoryEditorController editorController,
    CameraController? cameraController,
    void Function(Widget widget)? onShowBottomSheet,
    void Function(String message)? onShowToast,
  }) {
    final addon = _addons[id];
    if (addon == null || _initializedAddonIds.contains(id)) return;

    try {
      final granted = addon.requestedPermissions.toSet();
      final context = AddonContext(
        editor: EditorAPI(editorController, grantedPermissions: granted),
        camera: CameraAPI(cameraController, grantedPermissions: granted),
        media: MediaAPI(),
        elements: ElementsAPI(),
        history: HistoryAPI(editorController),
        ui: UIAPI(
          onRegisterSlot: (slot, widget) {
            UISlotSystem.instance.register(slot, (_) => widget);
          },
          onShowBottomSheet: onShowBottomSheet,
          onShowToast: onShowToast,
          grantedPermissions: granted,
        ),
        storage: StorageAPI(),
        events: EventBus.global,
      );

      addon.initialize(context);
      _initializedAddonIds.add(id);
      _enabledAddonIds.add(id);
      _addonErrors.remove(id);
      EventBus.global.emit(AddonLifecycleEvent(addonId: id, state: 'enabled'));
    } catch (e, stack) {
      debugPrint('[AddonManager] Error enabling addon $id: $e\n$stack');
      _addonErrors[id] = e.toString();
    }
    notifyListeners();
  }

  /// Disable an addon.
  void disable(String id) {
    final addon = _addons[id];
    if (addon == null || !_enabledAddonIds.contains(id)) return;

    try {
      addon.destroy();
      _enabledAddonIds.remove(id);
      _initializedAddonIds.remove(id);
      EventBus.global.emit(AddonLifecycleEvent(addonId: id, state: 'disabled'));
    } catch (e, stack) {
      debugPrint('[AddonManager] Error destroying addon $id: $e\n$stack');
      _addonErrors[id] = e.toString();
    }
    notifyListeners();
  }

  /// Initialize all registered addons (including `autoEnable: true` addons not yet initialized).
  void initializeAll({
    required StoryEditorController editorController,
    CameraController? cameraController,
  }) {
    for (final id in List<String>.from(_addons.keys)) {
      if (!_initializedAddonIds.contains(id)) {
        enable(
          id,
          editorController: editorController,
          cameraController: cameraController,
        );
      }
    }
  }
}
