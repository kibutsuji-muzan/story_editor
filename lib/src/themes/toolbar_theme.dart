import 'package:flutter/material.dart';
import 'story_design_tokens.dart';

class ToolbarTheme {
  final Color barColor;
  final double iconSize;
  final Color activeIconColor;
  final Color inactiveIconColor;
  final BorderRadiusGeometry barBorderRadius;
  final double barMaxHeightFactor;
  final double blurSigma;
  final Duration animationDuration;
  final Size buttonSize;
  final Color buttonBackgroundColor;
  final Color buttonDisabledBackgroundColor;
  final Color buttonHoverColor;
  final Color buttonHighlightColor;
  final double buttonElevation;
  final EdgeInsetsGeometry buttonMargin;

  const ToolbarTheme({
    this.barColor = StoryDesignTokens.glass,
    this.iconSize = 18.0,
    this.activeIconColor = StoryDesignTokens.inkPrimary,
    this.inactiveIconColor = StoryDesignTokens.inkMuted,
    this.barBorderRadius = const BorderRadius.all(Radius.circular(100)),
    this.barMaxHeightFactor = 0.72,
    this.blurSigma = StoryDesignTokens.glassBlurSigma,
    this.animationDuration = StoryDesignTokens.motionStandard,
    this.buttonSize = const Size(40, 40),
    this.buttonBackgroundColor = Colors.transparent,
    this.buttonDisabledBackgroundColor = Colors.transparent,
    this.buttonHoverColor = Colors.white12,
    this.buttonHighlightColor = Colors.white24,
    this.buttonElevation = 0.0,
    this.buttonMargin = EdgeInsets.zero,
  });
}
