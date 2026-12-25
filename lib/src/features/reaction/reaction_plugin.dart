import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/editor_layer.dart';
import '../../core/utils/layer_utils.dart';
import '../../plugins/editor_plugin.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import '../../widgets/story_sticker_surface.dart';
import 'reaction_layer.dart';

class ReactionPlugin extends EditorPlugin {
  static const List<String> presets = [
    '🔥', '❤️', '😂', '😍', '👏', '🎉',
    '💯', '🥹', '🤯', '🙏', '✨', '💀',
  ];

  const ReactionPlugin()
      : super(id: 'reaction', name: 'Reaction', icon: LucideIcons.heart);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.reaction};

  @override
  Set<String> get supportedWidgetTypes => const {'reaction'};

  @override
  EditorLayer createLayer() => ReactionLayer(id: '');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    final reaction = layer as ReactionLayer;
    return StoryStickerCard(
      theme: reaction.style,
      borderRadius: StoryDesignTokens.radiusPill,
      padding: EdgeInsets.zero,
      child: SizedBox(
        width: 58,
        height: 58,
        child: Center(
          child: Text(
            reaction.emoji,
            style: const TextStyle(fontSize: 28, height: 1.0),
          ),
        ),
      ),
    );
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) =>
      (layer as ReactionLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) =>
      ReactionLayer.fromJson(json);

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await showStoryWidgetSheet(
      context,
      controller,
      (_) => _ReactionPickerSheet(controller: controller),
    );
  }
}

class _ReactionPickerSheet extends StatefulWidget {
  final StoryEditorController controller;
  const _ReactionPickerSheet({required this.controller});

  @override
  State<_ReactionPickerSheet> createState() => _ReactionPickerSheetState();
}

class _ReactionPickerSheetState extends State<_ReactionPickerSheet> {
  String _emoji = ReactionPlugin.presets.first;
  StoryWidgetTheme _style = StoryWidgetTheme.dark;

  void _add() {
    HapticFeedback.selectionClick();
    widget.controller.addLayer(
      ReactionLayer(
        id: LayerUtils.generateUniqueId('reaction'),
        emoji: _emoji,
        style: _style,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Reaction',
          style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600),
        ),
        const SizedBox(height: 14),
        Center(
          child: const ReactionPlugin().buildLayer(
            context,
            ReactionLayer(id: 'preview', emoji: _emoji, style: _style),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final e in ReactionPlugin.presets)
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _emoji = e);
                },
                child: AnimatedContainer(
                  duration: StoryDesignTokens.motionMicro,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _emoji == e
                        ? StoryDesignTokens.azure
                        : StoryDesignTokens.graphite,
                    borderRadius:
                        BorderRadius.circular(StoryDesignTokens.radiusControl),
                  ),
                  child: Center(
                    child: Text(e, style: const TextStyle(fontSize: 22)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        WidgetStyleSelector(
          value: _style,
          onChanged: (s) => setState(() => _style = s),
        ),
        const SizedBox(height: 16),
        GlassPillButton(
          label: 'Add Reaction',
          primary: true,
          height: 46,
          onPressed: _add,
        ),
      ],
    );
  }
}
