import 'package:flutter/widgets.dart';
import '../core/controllers/story_editor_controller.dart';
import '../core/models/editor_layer.dart';
import '../features/location/location_layer.dart';
import '../ui/stories/interactive_story_layer.dart';

/// Callbacks provided to third-party plugins rendering interactive widgets
/// inside [StoryPreviewScreen] and [StoryViewerScreen].
class StoryInteractionContext {
  final ValueChanged<StoryWidgetInteraction>? onInteraction;
  final ValueChanged<bool>? onPauseChanged;
  final ValueChanged<String>? onEmojiBurst;
  final ValueChanged<String>? onLinkTap;
  final ValueChanged<LocationLayer>? onLocationTap;

  const StoryInteractionContext({
    this.onInteraction,
    this.onPauseChanged,
    this.onEmojiBurst,
    this.onLinkTap,
    this.onLocationTap,
  });

  /// Emits a typed interaction event to the host app.
  void emit(
    String layerId,
    String widgetType, [
    Map<String, dynamic> payload = const {},
  ]) {
    onInteraction?.call(
      StoryWidgetInteraction(
        layerId: layerId,
        widgetType: widgetType,
        payload: payload,
      ),
    );
  }

  /// Requests pausing/resuming the story timer during interaction.
  void setPaused(bool paused) => onPauseChanged?.call(paused);

  /// Triggers the bottom-to-half-screen fading emoji burst overlay.
  void burstEmoji(String emoji) => onEmojiBurst?.call(emoji);
}

abstract class EditorPlugin {
  final String id;
  final String name;
  final IconData icon;

  const EditorPlugin({
    required this.id,
    required this.name,
    required this.icon,
  });

  /// Optional plugin metadata for community compatibility checks.
  String get version => '1.0.0';
  String get description => '';
  String get minSdkVersion => '0.0.1';
  List<String> get dependencies => const [];

  /// Unique string routing key for custom layers (prevents collisions when
  /// multiple third-party plugins share [LayerType.custom]).
  String get layerTypeKey => id;

  Set<LayerType> get supportedLayerTypes => const {};

  Set<String> get supportedWidgetTypes => {id};

  bool supportsLayer(EditorLayer layer) {
    return supportedLayerTypes.contains(layer.type);
  }

  bool supportsJson(Map<String, dynamic> json) {
    final widgetType = json['widget']?.toString().toLowerCase();
    final customType = json['customType']?.toString().toLowerCase();
    final elementType = (json['element'] is Map)
        ? json['element']['type']?.toString().toLowerCase()
        : null;

    bool matches(String? candidate) {
      if (candidate == null || candidate.isEmpty) return false;
      return supportedWidgetTypes.any((type) {
        final normalizedType = type.toLowerCase();
        return candidate == normalizedType ||
            candidate.contains(normalizedType);
      });
    }

    return matches(customType) || matches(elementType) || matches(widgetType);
  }

  EditorLayer createLayer();

  Widget buildLayer(BuildContext context, EditorLayer layer);

  /// Optional interactive renderer used inside compiled Story View
  /// (`StoryPreviewScreen` / `StoryViewerScreen`).
  /// Return `null` to fall back to non-interactive [buildLayer].
  Widget? buildInteractiveLayer(
    BuildContext context,
    EditorLayer layer,
    StoryInteractionContext interaction,
  ) =>
      null;

  /// Optional widget UI preview shown inside the Widgets sheet when
  /// `StoryEditorConfig.widgetDisplayStyle` is `WidgetDisplayStyle.preview`.
  Widget? buildPreview(BuildContext context) => null;

  /// Optional edit sheet for modifying an already-placed layer.
  Widget? buildSettingsSheet(BuildContext context, EditorLayer layer) => null;

  /// Concise label shown on this element's row in `VideoTimelineScreen`.
  String timelineLabel(EditorLayer layer) => name;

  Map<String, dynamic> toJson(EditorLayer layer);

  EditorLayer fromJson(Map<String, dynamic> json);

  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {}
}

/// Convenience mixin for third-party plugins that provide interactive Story View
/// widgets without modifying any core SDK files.
mixin InteractiveStoryPluginMixin on EditorPlugin {
  @override
  Widget? buildInteractiveLayer(
    BuildContext context,
    EditorLayer layer,
    StoryInteractionContext interaction,
  );
}

/// Convenience mixin for custom plugins declaring version & dependency metadata.
mixin PluginMetadataMixin on EditorPlugin {
  @override
  String get version;
  @override
  String get description;
  @override
  String get minSdkVersion => '0.0.1';
  @override
  List<String> get dependencies => const [];
}
