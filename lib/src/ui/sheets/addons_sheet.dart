import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../addons/addon_manager.dart';
import '../../core/controllers/story_editor_controller.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';

/// Dark-room Addon Manager sheet matching Penpot board `10 · Addons & Export`.
class AddonsSheet extends StatelessWidget {
  final StoryEditorController controller;

  const AddonsSheet({super.key, required this.controller});

  static Future<void> show(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    controller.setOverlayActive(true);
    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.45),
        builder: (_) => AddonsSheet(controller: controller),
      );
    } finally {
      controller.setOverlayActive(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AddonManager.instance,
      builder: (ctx, _) {
        final addons = AddonManager.instance.allAddons;

        return StoryModalSheet(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.puzzle,
                      color: StoryDesignTokens.azureGlow, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    'Addons',
                    style: StoryDesignTokens.uiStyle(16, weight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: StoryDesignTokens.graphite,
                  borderRadius: BorderRadius.circular(24),
                  border: StoryDesignTokens.hairlineBorder(0.08),
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < addons.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      _AddonRow(
                        name: addons[i].name,
                        description: addons[i].description,
                        enabled: AddonManager.instance.isEnabled(addons[i].id),
                        onChanged: (enabled) {
                          if (enabled) {
                            AddonManager.instance.enable(
                              addons[i].id,
                              editorController: controller,
                            );
                          } else {
                            AddonManager.instance.disable(addons[i].id);
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GlassPillButton(
                label: 'Done',
                primary: true,
                height: 44,
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AddonRow extends StatelessWidget {
  final String name;
  final String description;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _AddonRow({
    required this.name,
    required this.description,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tint = enabled ? StoryDesignTokens.azureGlow : StoryDesignTokens.inkMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: enabled ? 0.16 : 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(LucideIcons.puzzle, color: tint, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: StoryDesignTokens.uiStyle(14, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StoryDesignTokens.uiStyle(
                    11.5,
                    color: StoryDesignTokens.inkMuted,
                    weight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          AmberToggle(value: enabled, onChanged: onChanged),
        ],
      ),
    );
  }
}
