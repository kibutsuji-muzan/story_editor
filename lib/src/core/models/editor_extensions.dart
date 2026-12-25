import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../themes/story_design_tokens.dart';
import '../../ui/export/export_settings_sheet.dart';
import '../../ui/stories/stories_home_screen.dart';
import '../controllers/story_editor_controller.dart';
import 'editor_layer.dart';

/// Result returned by a host-supplied [StoryExporter].
class StoryExportResult {
  final bool success;
  final String? outputPath;
  final String? mimeType;
  final String? errorMessage;

  const StoryExportResult({
    required this.success,
    this.outputPath,
    this.mimeType,
    this.errorMessage,
  });

  const StoryExportResult.ok({required String outputPath, String? mimeType})
      : this(success: true, outputPath: outputPath, mimeType: mimeType);

  const StoryExportResult.failure(String message)
      : this(success: false, errorMessage: message);
}

/// Pluggable rendering/export backend API (e.g. FFmpeg MP4 muxer, native encoder,
/// or custom local PNG/JSON pipeline) injected without modifying SDK internals.
abstract interface class StoryExporter {
  Future<StoryExportResult> exportStory({
    required StoryEditorController controller,
    required StoryExportOptions options,
    String? filterId,
    String? effectId,
    void Function(double progress)? onProgress,
  });
}

/// Optional UI builder overrides enabling host apps to replace individual
/// chrome surfaces without forking `story_editor`.
class StoryEditorBuilders {
  final Widget Function(
    BuildContext context,
    StoryEditorController controller,
    VoidCallback toggleRail,
    bool railExpanded,
  )? railBuilder;

  final Widget Function(
    BuildContext context,
    StoryEditorController controller,
    VoidCallback onOpenPreview,
  )? bottomActionBuilder;

  final Widget Function(
    BuildContext context,
    StoryEditorController controller,
  )? widgetsSheetBuilder;

  final Widget Function(
    BuildContext context,
    StoryEditorController controller,
  )? timelineBuilder;

  final Widget Function(
    BuildContext context,
    ValueChanged<StoryExportOptions> onExport,
  )? exportSheetBuilder;

  final Widget Function(
    BuildContext context,
    StoryOwnerInsights insights,
  )? ownerInsightsBuilder;

  final Widget Function(
    BuildContext context,
    EditorLayer layer,
    Widget defaultWidget,
  )? layerWrapperBuilder;

  final Widget Function(BuildContext context, String statusLabel)?
      loadingBuilder;

  final Widget Function(BuildContext context, Object error, VoidCallback retry)?
      errorBuilder;

  const StoryEditorBuilders({
    this.railBuilder,
    this.bottomActionBuilder,
    this.widgetsSheetBuilder,
    this.timelineBuilder,
    this.exportSheetBuilder,
    this.ownerInsightsBuilder,
    this.layerWrapperBuilder,
    this.loadingBuilder,
    this.errorBuilder,
  });
}

/// Runtime `ThemeExtension` allowing host apps to override Story Editor colors,
/// radii, and blur without modifying [StoryDesignTokens] source constants.
@immutable
class StoryThemeData extends ThemeExtension<StoryThemeData> {
  final Color primaryAccent;
  final Color primaryAccentGlow;
  final Color surface;
  final Color elevatedSurface;
  final Color sheetBackground;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color danger;
  final double cardRadius;
  final double sheetRadius;
  final double blurSigma;

  const StoryThemeData({
    this.primaryAccent = StoryDesignTokens.azure,
    this.primaryAccentGlow = StoryDesignTokens.azureGlow,
    this.surface = StoryDesignTokens.graphite,
    this.elevatedSurface = StoryDesignTokens.carbon,
    this.sheetBackground = StoryDesignTokens.glassStrong,
    this.inkPrimary = StoryDesignTokens.inkPrimary,
    this.inkSecondary = StoryDesignTokens.inkSecondary,
    this.inkMuted = StoryDesignTokens.inkMuted,
    this.danger = StoryDesignTokens.danger,
    this.cardRadius = StoryDesignTokens.radiusCard,
    this.sheetRadius = StoryDesignTokens.radiusSheet,
    this.blurSigma = StoryDesignTokens.glassBlurSigma,
  });

  /// Resolves the active [StoryThemeData] from [BuildContext], or defaults.
  static StoryThemeData of(BuildContext context) {
    return Theme.of(context).extension<StoryThemeData>() ??
        const StoryThemeData();
  }

  @override
  StoryThemeData copyWith({
    Color? primaryAccent,
    Color? primaryAccentGlow,
    Color? surface,
    Color? elevatedSurface,
    Color? sheetBackground,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? danger,
    double? cardRadius,
    double? sheetRadius,
    double? blurSigma,
  }) {
    return StoryThemeData(
      primaryAccent: primaryAccent ?? this.primaryAccent,
      primaryAccentGlow: primaryAccentGlow ?? this.primaryAccentGlow,
      surface: surface ?? this.surface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      sheetBackground: sheetBackground ?? this.sheetBackground,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      danger: danger ?? this.danger,
      cardRadius: cardRadius ?? this.cardRadius,
      sheetRadius: sheetRadius ?? this.sheetRadius,
      blurSigma: blurSigma ?? this.blurSigma,
    );
  }

  @override
  StoryThemeData lerp(covariant ThemeExtension<StoryThemeData>? other, double t) {
    if (other is! StoryThemeData) return this;
    return StoryThemeData(
      primaryAccent: Color.lerp(primaryAccent, other.primaryAccent, t)!,
      primaryAccentGlow:
          Color.lerp(primaryAccentGlow, other.primaryAccentGlow, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      sheetBackground: Color.lerp(sheetBackground, other.sheetBackground, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      cardRadius: lerpDouble(cardRadius, other.cardRadius, t)!,
      sheetRadius: lerpDouble(sheetRadius, other.sheetRadius, t)!,
      blurSigma: lerpDouble(blurSigma, other.blurSigma, t)!,
    );
  }
}
