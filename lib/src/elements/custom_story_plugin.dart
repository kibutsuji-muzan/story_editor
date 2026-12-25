import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/controllers/story_editor_controller.dart';
import '../core/models/editor_layer.dart';
import '../plugins/editor_plugin.dart';
import 'story_element.dart';
import 'element_registry.dart';

/// Plugin providing rendering and JSON serialization for generic / addon StoryElements.
class CustomStoryPlugin extends EditorPlugin {
  const CustomStoryPlugin()
      : super(
          id: 'custom',
          name: 'Custom Element',
          icon: LucideIcons.shapes,
        );

  @override
  Set<LayerType> get supportedLayerTypes => {LayerType.custom};

  @override
  Set<String> get supportedWidgetTypes => {'custom'};

  @override
  EditorLayer createLayer() {
    return CustomStoryLayer(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      customType: 'custom',
      element: StoryElement(
        id: 'el_${DateTime.now().millisecondsSinceEpoch}',
        type: 'custom',
      ),
    );
  }

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    if (layer is CustomStoryLayer) {
      final rendered = ElementRegistry.instance.buildElement(context, layer.element);
      if (rendered != null) return rendered;
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          layer.element.type.toUpperCase(),
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  EditorLayer fromJson(Map<String, dynamic> json) {
    return CustomStoryLayer.fromJson(json);
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) {
    if (layer is CustomStoryLayer) {
      return layer.toJson();
    }
    return layer.toJson();
  }

  @override
  Future<void> onTap(BuildContext context, StoryEditorController controller) async {}
}
