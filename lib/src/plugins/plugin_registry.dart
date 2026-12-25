import 'package:flutter/widgets.dart';
import 'package:story_editor/src/features/image/image_plugin.dart';

import 'editor_plugin.dart';
import '../elements/custom_story_plugin.dart';
import '../elements/story_element.dart';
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

/// Hash-indexed plugin registry providing O(1) lookup by ID, custom string
/// type key, [LayerType], and JSON widget key so multiple third-party plugins
/// sharing [LayerType.custom] never collide.
class PluginRegistry {
  static final PluginRegistry instance = PluginRegistry.builtIn();

  final List<EditorPlugin> _plugins = [];
  final Map<String, EditorPlugin> _byId = {};
  final Map<LayerType, EditorPlugin> _byLayerType = {};
  final Map<String, EditorPlugin> _byCustomType = {};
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
    _byCustomType.putIfAbsent(plugin.layerTypeKey.toLowerCase(), () => plugin);
    for (final lt in plugin.supportedLayerTypes) {
      // First plugin registered for a built-in LayerType owns it; custom
      // plugins are disambiguated by string key in _byCustomType below.
      _byLayerType.putIfAbsent(lt, () => plugin);
    }
    for (final wt in plugin.supportedWidgetTypes) {
      final key = wt.toLowerCase();
      _byWidgetType.putIfAbsent(key, () => plugin);
      _byCustomType.putIfAbsent(key, () => plugin);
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
    _byCustomType.removeWhere((_, p) => p.id == id);
    _byWidgetType.removeWhere((_, p) => p.id == id);
  }

  EditorPlugin? pluginForId(String id) => _byId[id];

  /// Looks up a plugin by its string key (case-insensitive) so multiple
  /// `LayerType.custom` plugins coexist without overwriting each other.
  EditorPlugin? pluginForCustomType(String customType) =>
      _byCustomType[customType.toLowerCase()];

  /// Resolves the owning plugin for [layer], checking custom string keys
  /// before falling back to [LayerType] and linear predicate scan.
  EditorPlugin? pluginForLayer(EditorLayer layer) {
    if (layer is CustomStoryLayer) {
      final byCustom = _byCustomType[layer.customType.toLowerCase()] ??
          _byCustomType[layer.element.type.toLowerCase()];
      if (byCustom != null) return byCustom;
      return const CustomStoryPlugin();
    }
    final exact = _byLayerType[layer.type];
    if (exact != null) return exact;
    for (final plugin in _plugins) {
      if (plugin.supportsLayer(layer)) return plugin;
    }
    return null;
  }

  /// Resolves a plugin from serialized JSON (`customType` -> `element.type`
  /// -> `widget` -> fuzzy `supportsJson` fallback).
  EditorPlugin? pluginForJson(Map<String, dynamic> json) {
    final customType = json['customType']?.toString().toLowerCase();
    if (customType != null && customType.isNotEmpty) {
      final exactCustom = _byCustomType[customType];
      if (exactCustom != null) return exactCustom;
    }
    final element = json['element'];
    if (element is Map) {
      final elType = element['type']?.toString().toLowerCase();
      if (elType != null && elType.isNotEmpty) {
        final exactEl = _byCustomType[elType];
        if (exactEl != null) return exactEl;
      }
    }
    final raw = json['widget']?.toString().toLowerCase();
    if (raw != null && raw.isNotEmpty) {
      final exact = _byWidgetType[raw];
      if (exact != null) return exact;
      if (raw == 'custom') return const CustomStoryPlugin();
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

  Widget? buildInteractiveLayer(
    BuildContext context,
    EditorLayer layer,
    StoryInteractionContext interaction,
  ) {
    return pluginForLayer(layer)?.buildInteractiveLayer(
      context,
      layer,
      interaction,
    );
  }

  Widget? buildSettingsSheet(BuildContext context, EditorLayer layer) {
    return pluginForLayer(layer)?.buildSettingsSheet(context, layer);
  }

  String timelineLabel(EditorLayer layer) {
    return pluginForLayer(layer)?.timelineLabel(layer) ?? 'Layer';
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
