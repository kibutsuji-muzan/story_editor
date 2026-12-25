import 'package:flutter/material.dart';
import 'story_design_tokens.dart';

class EditorTheme {
  final Color backgroundColor;
  final Color primaryColor;
  final Color accentColor;

  const EditorTheme({
    this.backgroundColor = StoryDesignTokens.obsidian,
    this.primaryColor = StoryDesignTokens.azure,
    this.accentColor = StoryDesignTokens.azureGlow,
  });
}
