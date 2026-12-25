import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/editor_layer.dart';
import '../../plugins/editor_plugin.dart';
import '../../ui/sheets/assets_browser_sheet.dart';
import 'sticker_layer.dart';
import 'sticker_layer_widget.dart';

class StickerPlugin extends EditorPlugin {
  const StickerPlugin()
    : super(id: 'sticker', name: 'Stickers', icon: LucideIcons.smile);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.sticker};

  @override
  Set<String> get supportedWidgetTypes => const {'sticker', 'gif'};

  @override
  EditorLayer createLayer() => StickerLayer(id: '', url: '');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    return StickerLayerWidget(layer: layer as StickerLayer);
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) {
    return (layer as StickerLayer).toJson();
  }

  @override
  EditorLayer fromJson(Map<String, dynamic> json) {
    return StickerLayer.fromJson(json);
  }

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await AssetsBrowserSheet.show(context, controller);
  }
}
