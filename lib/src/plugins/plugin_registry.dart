import 'package:flutter/widgets.dart';
import 'package:story_editor/src/features/image/image_plugin.dart';

import 'editor_plugin.dart';
import '../features/polls/polls_plugin.dart';
import '../features/sticker/sticker_plugin.dart';
import '../features/text/text_plugin.dart';
import '../core/models/editor_layer.dart';
import '../core/controllers/story_editor_controller.dart';
import '../features/drawing/drawing_plugin.dart';
import '../features/location/location_plugin.dart';
import '../features/link/link_plugin.dart';
import '../features/datetime/datetime_plugin.dart';
import '../features/question/question_plugin.dart';
import '../features/emoji_slider/emoji_slider_plugin.dart';
import '../features/countdown/countdown_plugin.dart';
import '../features/reaction/reaction_plugin.dart';

/// Hash-indexed plugin registry providing O(1) lookup by ID, layer type, and widget key.
class PluginRegistry {
  static final PluginRegistry instance = PluginRegistry.builtIn();

  final List<EditorPlugin> _plugins = [];
  final Map<String, EditorPlugin> _byId = {};
  final Map<LayerType, EditorPlugin> _byLayerType = {};
  final Map<String, EditorPlugin> _byWidgetType = {};

  PluginRegistry({Iterable<EditorPlugin> plugins = const []}) {
    registerAll(plugins);
  }

  factory PluginRegistry.builtIn() {
    return PluginRegistry(
      plugins: const [
        StickerPlugin(),
        ImagePlugin(),
        PollsPlugin(),
        TextPlugin(),
        DrawingPlugin(),
        LocationPlugin(),
        LinkPlugin(),
        DateTimePlugin(),
        QuestionPlugin(),
        EmojiSliderPlugin(),
        CountdownPlugin(),
        ReactionPlugin(),
      ],
    );
  }

  List<EditorPlugin> get plugins => List.unmodifiable(_plugins);

  void register(EditorPlugin plugin) {
    if (_byId.containsKey(plugin.id)) return;
    _plugins.add(plugin);
    _byId[plugin.id] = plugin;
    for (final lt in plugin.supportedLayerTypes) {
      _byLayerType.putIfAbsent(lt, () => plugin);
    }
    for (final wt in plugin.supportedWidgetTypes) {
      _byWidgetType.putIfAbsent(wt.toLowerCase(), () => plugin);
    }
  }

  void registerAll(Iterable<EditorPlugin> plugins) {
    for (final plugin in plugins) {
      register(plugin);
    }
  }

  void unregister(String id) {
    final removed = _byId.remove(id);
    if (removed == null) return;
    _plugins.removeWhere((p) => p.id == id);
    _byLayerType.removeWhere((_, p) => p.id == id);
    _byWidgetType.removeWhere((_, p) => p.id == id);
  }

  EditorPlugin? pluginForId(String id) => _byId[id];

  EditorPlugin? pluginForLayer(EditorLayer layer) => _byLayerType[layer.type];

  EditorPlugin? pluginForJson(Map<String, dynamic> json) {
    final raw = json['widget']?.toString().toLowerCase();
    if (raw != null && raw.isNotEmpty) {
      final exact = _byWidgetType[raw];
      if (exact != null) return exact;
    }
    // Fallback only for fuzzy legacy widget names (e.g., "text_v1") or custom predicates.
    for (final plugin in _plugins) {
      if (plugin.supportsJson(json)) return plugin;
    }
    return null;
  }

  Widget buildLayer(BuildContext context, EditorLayer layer) {
    return pluginForLayer(layer)?.buildLayer(context, layer) ??
        const SizedBox.shrink();
  }

  Map<String, dynamic> toJson(EditorLayer layer) {
    return pluginForLayer(layer)?.toJson(layer) ?? layer.toJson();
  }

  EditorLayer? fromJson(Map<String, dynamic> json) {
    return pluginForJson(json)?.fromJson(json);
  }

  Future<bool> handleTap(
    String id,
    BuildContext context,
    StoryEditorController controller,
  ) async {
    final plugin = _byId[id];
    if (plugin == null) return false;
    await plugin.onTap(context, controller);
    return true;
  }
}
