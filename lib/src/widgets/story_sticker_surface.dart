import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/controllers/story_editor_controller.dart';
import '../core/models/editor_extensions.dart';
import '../themes/story_design_tokens.dart';
import 'hud_primitives.dart';

/// Shared visual style across all built-in story widgets.
enum StoryWidgetTheme { dark, light, accent }

/// Palette resolved for a given [StoryWidgetTheme].
class StoryWidgetPalette {
  final Color background;
  final Color surface;
  final Color foreground;
  final Color secondary;
  final Color accent;
  final Color accentForeground;
  final Color border;

  const StoryWidgetPalette({
    required this.background,
    required this.surface,
    required this.foreground,
    required this.secondary,
    required this.accent,
    required this.accentForeground,
    required this.border,
  });

  static StoryWidgetPalette of(
    StoryWidgetTheme theme, {
    StoryThemeData? storyTheme,
  }) {
    final accent = storyTheme?.primaryAccent ?? StoryDesignTokens.azure;
    return switch (theme) {
      StoryWidgetTheme.dark => StoryWidgetPalette(
          background: storyTheme?.surface.withValues(alpha: 0.90) ??
              const Color(0xD9141418),
          surface: Colors.white.withValues(alpha: 0.10),
          foreground: storyTheme?.inkPrimary ?? StoryDesignTokens.inkPrimary,
          secondary: storyTheme?.inkSecondary ?? StoryDesignTokens.inkSecondary,
          accent: accent,
          accentForeground: Colors.white,
          border: Colors.white.withValues(alpha: 0.12),
        ),
      StoryWidgetTheme.light => StoryWidgetPalette(
          background: const Color(0xF7FFFFFF),
          surface: const Color(0xFFF1F1F4),
          foreground: StoryDesignTokens.obsidian,
          secondary: const Color(0xFF63636B),
          accent: accent,
          accentForeground: Colors.white,
          border: Colors.black.withValues(alpha: 0.06),
        ),
      StoryWidgetTheme.accent => StoryWidgetPalette(
          background: accent.withValues(alpha: 0.95),
          surface: Colors.white.withValues(alpha: 0.18),
          foreground: Colors.white,
          secondary: Colors.white.withValues(alpha: 0.82),
          accent: Colors.white,
          accentForeground: accent,
          border: Colors.transparent,
        ),
    };
  }
}

/// Shared matte rounded container for all built-in story widgets.
class StoryStickerCard extends StatelessWidget {
  final StoryWidgetTheme theme;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final Widget child;
  final double? width;

  const StoryStickerCard({
    super.key,
    required this.theme,
    this.borderRadius = StoryDesignTokens.radiusCard,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.width,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final storyTheme = StoryThemeData.of(context);
    final palette = StoryWidgetPalette.of(theme, storyTheme: storyTheme);
    final radius = borderRadius == StoryDesignTokens.radiusCard
        ? storyTheme.cardRadius
        : borderRadius;
    return Container(
      width: width,
      padding: padding,
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(radius),
        border: palette.border.a > 0 ? Border.all(color: palette.border, width: 1) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Shared segmented selector for `Dark` / `Light` / `Accent` widget themes.
class WidgetStyleSelector extends StatelessWidget {
  final StoryWidgetTheme value;
  final ValueChanged<StoryWidgetTheme> onChanged;

  const WidgetStyleSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: StoryDesignTokens.graphite,
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
        border: StoryDesignTokens.hairlineBorder(0.08),
      ),
      child: Row(
        children: [
          for (final style in StoryWidgetTheme.values)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(style);
                },
                child: AnimatedContainer(
                  duration: StoryDesignTokens.motionMicro,
                  curve: StoryDesignTokens.curveStandard,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == style
                        ? (style == StoryWidgetTheme.accent
                            ? StoryDesignTokens.azure
                            : Colors.white)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                  ),
                  child: Text(
                    switch (style) {
                      StoryWidgetTheme.dark => 'Dark',
                      StoryWidgetTheme.light => 'Light',
                      StoryWidgetTheme.accent => 'Accent',
                    },
                    style: StoryDesignTokens.uiStyle(
                      12.5,
                      color: value == style
                          ? (style == StoryWidgetTheme.accent
                              ? Colors.white
                              : StoryDesignTokens.inkInverse)
                          : StoryDesignTokens.inkSecondary,
                      weight: value == style ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared rounded matte input field used inside widget configuration sheets.
class WidgetSheetInput extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final bool autofocus;
  final TextInputAction textInputAction;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int maxLines;

  const WidgetSheetInput({
    super.key,
    required this.controller,
    required this.hintText,
    this.autofocus = false,
    this.textInputAction = TextInputAction.done,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: StoryDesignTokens.graphite,
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
        border: StoryDesignTokens.hairlineBorder(0.08),
      ),
      alignment: maxLines == 1 ? Alignment.centerLeft : Alignment.topLeft,
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: StoryDesignTokens.uiStyle(14, weight: FontWeight.w500),
        decoration: InputDecoration(
          border: InputBorder.none,
          isCollapsed: true,
          hintText: hintText,
          hintStyle: StoryDesignTokens.uiStyle(
            14,
            color: StoryDesignTokens.inkMuted,
            weight: FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

/// Helper to present a widget picker modal while hiding behind-layer chrome.
Future<void> showStoryWidgetSheet(
  BuildContext context,
  StoryEditorController controller,
  WidgetBuilder builder,
) async {
  controller.setOverlayActive(true);
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: StoryModalSheet(child: builder(ctx)),
      ),
    );
  } finally {
    controller.setOverlayActive(false);
  }
}
