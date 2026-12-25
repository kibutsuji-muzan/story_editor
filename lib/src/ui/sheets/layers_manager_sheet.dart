import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/editor_extensions.dart';
import '../../core/models/editor_layer.dart';
import '../../plugins/plugin_registry.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';

/// Reorderable Layers Manager sheet matching Penpot board `D2 · Layers Manager`.
class LayersManagerSheet extends StatelessWidget {
  final StoryEditorController controller;
  final VoidCallback? onAddLayer;
  final PluginRegistry? pluginRegistry;

  const LayersManagerSheet({
    super.key,
    required this.controller,
    this.onAddLayer,
    this.pluginRegistry,
  });

  static Future<void> show(
    BuildContext context,
    StoryEditorController controller, {
    VoidCallback? onAddLayer,
    PluginRegistry? pluginRegistry,
  }) async {
    controller.setOverlayActive(true);
    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => LayersManagerSheet(
          controller: controller,
          onAddLayer: onAddLayer,
          pluginRegistry: pluginRegistry,
        ),
      );
    } finally {
      controller.setOverlayActive(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (ctx, _) {
        final layers = controller.layers;
        final selectedId = controller.selectedLayerId;
        final registry = pluginRegistry ?? PluginRegistry.instance;
        final theme = StoryThemeData.of(ctx);

        return FractionallySizedBox(
          heightFactor: 0.66,
          child: StoryModalSheet(
            child: Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Layers',
                    style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: layers.isEmpty
                        ? Center(
                            child: Text(
                              'No layers added yet',
                              style: StoryDesignTokens.uiStyle(
                                13,
                                color: StoryDesignTokens.inkMuted,
                              ),
                            ),
                          )
                        : ReorderableListView.builder(
                            itemCount: layers.length,
                            onReorderItem: controller.reorderLayer,
                            itemBuilder: (_, idx) {
                              final layer = layers[idx];
                              final active = layer.id == selectedId;
                              final (ic, col) = _layerMeta(layer.type);
                              final settingsSheet =
                                  registry.buildSettingsSheet(ctx, layer);
                              return Container(
                                key: ValueKey(layer.id),
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: active
                                      ? theme.primaryAccent.withValues(alpha: 0.16)
                                      : theme.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: active
                                        ? theme.primaryAccent.withValues(alpha: 0.72)
                                        : Colors.white.withValues(alpha: 0.08),
                                  ),
                                ),
                                child: InkWell(
                                  onTap: () => controller.selectLayer(layer.id),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        LucideIcons.gripVertical,
                                        size: 16,
                                        color: StoryDesignTokens.inkMuted,
                                      ),
                                      const SizedBox(width: 10),
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: col.withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: Icon(ic, size: 17, color: col),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              layer.id,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: StoryDesignTokens.uiStyle(
                                                13,
                                                weight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              'layer.${layer.type.name}',
                                              style: StoryDesignTokens.monoStyle(
                                                10,
                                                color: active
                                                    ? StoryDesignTokens.azureGlow
                                                    : StoryDesignTokens.inkMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (settingsSheet != null)
                                        IconButton(
                                          iconSize: 16,
                                          tooltip: 'Settings',
                                          onPressed: () {
                                            showModalBottomSheet(
                                              context: ctx,
                                              isScrollControlled: true,
                                              backgroundColor: Colors.transparent,
                                              builder: (_) => settingsSheet,
                                            );
                                          },
                                          icon: Icon(
                                            LucideIcons.slidersHorizontal,
                                            color: theme.primaryAccentGlow,
                                          ),
                                        ),
                                      IconButton(
                                        iconSize: 16,
                                        tooltip: 'Duplicate',
                                        onPressed: () => controller.duplicateLayer(layer.id),
                                        icon: const Icon(
                                          LucideIcons.copy,
                                          color: StoryDesignTokens.inkSecondary,
                                        ),
                                      ),
                                      IconButton(
                                        iconSize: 16,
                                        tooltip: 'Delete',
                                        onPressed: () => controller.removeLayer(layer.id),
                                        icon: const Icon(
                                          LucideIcons.trash2,
                                          color: StoryDesignTokens.danger,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: GlassPillButton(
                          label: 'Duplicate',
                          icon: LucideIcons.copy,
                          onPressed: selectedId == null
                              ? null
                              : () => controller.duplicateLayer(selectedId),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GlassPillButton(
                          label: 'Delete',
                          icon: LucideIcons.trash2,
                          backgroundColor: StoryDesignTokens.dangerSoft,
                          foregroundColor: const Color(0xFFFECACA),
                          onPressed: selectedId == null
                              ? null
                              : () => controller.removeLayer(selectedId),
                        ),
                      ),
                      if (onAddLayer != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: GlassPillButton(
                            label: 'Add',
                            icon: LucideIcons.plus,
                            primary: true,
                            onPressed: () {
                              Navigator.pop(ctx);
                              onAddLayer!();
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static (IconData, Color) _layerMeta(LayerType type) => switch (type) {
        LayerType.text => (LucideIcons.type, StoryDesignTokens.azureGlow),
        LayerType.image => (LucideIcons.image, const Color(0xFF2563EB)),
        LayerType.sticker => (LucideIcons.sparkles, StoryDesignTokens.guide),
        LayerType.timer => (LucideIcons.timer, const Color(0xFFF97316)),
        LayerType.polls => (LucideIcons.barChart2, StoryDesignTokens.guide),
        LayerType.music => (LucideIcons.music, StoryDesignTokens.success),
        LayerType.drawing => (LucideIcons.penTool, const Color(0xFFF472B6)),
        LayerType.location => (LucideIcons.mapPin, const Color(0xFFF97316)),
        LayerType.link => (LucideIcons.link, StoryDesignTokens.azureGlow),
        LayerType.dateTime => (LucideIcons.calendarClock, StoryDesignTokens.inkPrimary),
        LayerType.question => (LucideIcons.messageCircleQuestionMark, const Color(0xFFBF5AF2)),
        LayerType.emojiSlider => (LucideIcons.slidersHorizontal, StoryDesignTokens.trimPink),
        LayerType.countdown => (LucideIcons.hourglass, const Color(0xFFF97316)),
        LayerType.reaction => (LucideIcons.heart, StoryDesignTokens.trimPink),
        LayerType.custom => (LucideIcons.shapes, StoryDesignTokens.inkSecondary),
      };
}
