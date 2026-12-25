import 'package:flutter/material.dart';
import 'story_design_tokens.dart';

class CanvasTheme {
  final Color gridColor;
  final double gridThickness;

  const CanvasTheme({
    this.gridColor = const Color(0x29FFFFFF),
    this.gridThickness = 1.0,
  });

  Color get safeZoneColor => StoryDesignTokens.guide;
}
