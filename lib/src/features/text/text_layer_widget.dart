import 'package:flutter/material.dart';
import '../../core/models/config.dart';
import '../../editor/story_editor.dart';
import '../../themes/story_design_tokens.dart';
import 'text_editor_sheet.dart';
import 'text_layer.dart';
import '../../core/services/dismissable_overlay.dart';

class TextLayerWidget extends StatelessWidget {
  final TextLayer layer;

  const TextLayerWidget({super.key, required this.layer});

  @override
  Widget build(BuildContext context) {
    final font = layer.fontFamily;
    final storyFont = StoryEditorConfig.findFont(font) ??
        StoryFont(
          name: 'default',
          styleBuilder: (style) => style.copyWith(fontFamily: font),
        );

    final baseStyle = TextStyle(
      color: layer.color,
      fontSize: layer.fontSize,
      fontWeight: FontWeight.bold,
      decoration: TextDecoration.none,
    );
    final textStyle = storyFont.styleBuilder(baseStyle);

    return GestureDetector(
      behavior: HitTestBehavior.deferToChild,
      onTap: () {
        final controller = StoryEditorScope.of(context, listen: false);
        controller.bringLayerToFront(layer.id, select: true);
        Navigator.push(
          context,
          PageRouteBuilder(
            opaque: false,
            transitionDuration: StoryDesignTokens.motionStandard,
            pageBuilder: (_, _, _) => StoryEditorOverlay(
              child: TextEditorSheet(
                controller: controller,
                existingLayer: layer,
              ),
            ),
            transitionsBuilder: (_, anim, _, child) => FadeTransition(
              opacity: CurvedAnimation(
                parent: anim,
                curve: StoryDesignTokens.curveStandard,
              ),
              child: child,
            ),
          ),
        );
      },
      child: Hero(
        tag: layer.id,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: layer.hasBackground
                ? const EdgeInsets.symmetric(horizontal: 15, vertical: 10)
                : EdgeInsets.zero,
            decoration: layer.hasBackground
                ? BoxDecoration(
                    color: StoryDesignTokens.obsidian.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(14),
                    border: StoryDesignTokens.hairlineBorder(0.14),
                  )
                : null,
            child: Text(
              layer.text,
              textAlign: layer.textAlign,
              style: textStyle,
            ),
          ),
        ),
      ),
    );
  }
}
