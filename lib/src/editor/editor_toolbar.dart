import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../features/music/music_layer.dart';
import '../plugins/plugin_registry.dart';
import '../themes/story_design_tokens.dart';
import '../themes/toolbar_theme.dart';
import '../widgets/hud_primitives.dart';
import 'story_editor.dart';

/// Minimal top HUD matching Penpot boards `01 · Editor (Collapsed)` & `02 · Expanded Rail`:
/// - Left: Back circle (`<`) + conditional Undo/Redo capsule (hidden until history exists)
/// - Center: Floating Now Playing frosted pill when a MusicLayer is attached
class EditorToolbar extends StatelessWidget {
  final VoidCallback? onTapClose;
  final VoidCallback? onTapText;
  final ToolbarTheme? theme;
  final PluginRegistry? pluginRegistry;

  const EditorToolbar({
    super.key,
    this.onTapClose,
    this.onTapText,
    this.theme,
    this.pluginRegistry,
  });

  @override
  Widget build(BuildContext context) {
    final controller = StoryEditorScope.of(context);
    final canUndo = controller.history.canUndo;
    final canRedo = controller.history.canRedo;
    final musicLayer = controller.layers.whereType<MusicLayer>().lastOrNull;

    return Row(
      children: [
        GlassCircleButton(
          icon: LucideIcons.chevronLeft,
          tooltip: 'Close',
          size: 44,
          iconSize: 21,
          onPressed: onTapClose ?? () => Navigator.of(context).maybePop(),
        ),
        if (canUndo || canRedo) ...[
          const SizedBox(width: 8),
          if (canUndo && !canRedo)
            GlassCircleButton(
              icon: LucideIcons.undo2,
              tooltip: 'Undo',
              size: 44,
              iconSize: 18,
              onPressed: controller.undo,
            )
          else if (!canUndo && canRedo)
            GlassCircleButton(
              icon: LucideIcons.redo2,
              tooltip: 'Redo',
              size: 44,
              iconSize: 18,
              onPressed: controller.redo,
            )
          else
            LiquidGlassSurface(
              tier: GlassTier.regular,
              borderRadius: StoryDesignTokens.radiusPill,
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Undo',
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      LucideIcons.undo2,
                      size: 18,
                      color: StoryDesignTokens.inkPrimary,
                    ),
                    onPressed: controller.undo,
                  ),
                  IconButton(
                    tooltip: 'Redo',
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      LucideIcons.redo2,
                      size: 18,
                      color: StoryDesignTokens.inkPrimary,
                    ),
                    onPressed: controller.redo,
                  ),
                ],
              ),
            ),
        ],

        // Floating Now Playing audio pill (matches Penpot board 01)
        Expanded(
          child: musicLayer != null && !canUndo && !canRedo
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: LiquidGlassSurface(
                      tier: GlassTier.regular,
                      borderRadius: StoryDesignTokens.radiusPill,
                      height: 40,
                      padding: const EdgeInsets.only(left: 12, right: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.music,
                            size: 14,
                            color: StoryDesignTokens.inkPrimary,
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              musicLayer.subtitle.isNotEmpty
                                  ? '${musicLayer.title} · ${musicLayer.subtitle}'
                                  : (musicLayer.title.isEmpty ? 'Music' : musicLayer.title),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StoryDesignTokens.uiStyle(12.5, weight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => controller.removeLayer(musicLayer.id),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                LucideIcons.x,
                                size: 12,
                                color: StoryDesignTokens.inkPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        // Reserve right-edge space so the floating vertical rail never collides.
        const SizedBox(width: 58),
      ],
    );
  }
}
