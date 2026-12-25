import 'package:flutter/material.dart';

abstract class StoryConfig {
  final String name;
  const StoryConfig({required this.name});
}

class StoryFont extends StoryConfig {
  final TextStyle Function(TextStyle style) styleBuilder;
  final String? textToShow;
  const StoryFont({
    required this.styleBuilder,
    required super.name,
    this.textToShow = 'Aa',
  });
}

class StoryColor extends StoryConfig {
  final Color color;
  const StoryColor({required this.color, required super.name});
}

TextStyle _buildStyle(TextStyle style) => style;

/// Controls how widgets and plugins are displayed inside the Widgets sheet.
enum WidgetDisplayStyle {
  /// Renders each plugin's live/scaled widget UI preview (default).
  preview,

  /// Renders compact pill chips with an icon and label.
  labelWithIcon,
}

class StoryEditorConfig {
  final List<StoryFont> fonts;
  final List<StoryColor> colors;
  /// Optional default UI font override. Falls back to the host app's custom
  /// ThemeData font if set, otherwise bundled `Inter`.
  final String? defaultFontFamily;
  /// How widgets and plugins render in `AssetsBrowserSheet`.
  final WidgetDisplayStyle widgetDisplayStyle;
  final int maxLayersCount;
  final double minFontSize;
  final double maxFontSize;
  final double minScaleFactor;
  final double maxScaleFactor;

  // Feature Toggles
  final bool enableText;
  final bool enableImage;
  final bool enableSticker;
  final bool enableTimer;
  final bool enablePolls;
  final bool enableMusic;

  const StoryEditorConfig({
    this.fonts = defaultFonts,
    this.colors = defaultColors,
    this.defaultFontFamily,
    this.widgetDisplayStyle = WidgetDisplayStyle.preview,
    this.maxLayersCount = 20,
    this.minFontSize = 12.0,
    this.maxFontSize = 100.0,
    this.minScaleFactor = 0.5,
    this.maxScaleFactor = 4.0,
    this.enableText = true,
    this.enableImage = true,
    this.enableSticker = true,
    this.enableTimer = true,
    this.enablePolls = true,
    this.enableMusic = true,
  });

  static StoryEditorConfig _instance = const StoryEditorConfig();
  static Map<String, StoryFont>? _fontCache;
  static Map<int, int>? _colorIndexCache;

  static StoryEditorConfig get instance => _instance;

  static set instance(StoryEditorConfig config) {
    _instance = config;
    _fontCache = null;
    _colorIndexCache = null;
  }

  /// O(1) cached font lookup by name.
  static StoryFont? findFont(String name) {
    final cache = _fontCache ??= {
      for (final f in _instance.fonts) f.name: f,
    };
    return cache[name];
  }

  /// O(1) cached color index lookup by ARGB value.
  static int findColorIndex(int argb) {
    final cache = _colorIndexCache ??= {
      for (int i = 0; i < _instance.colors.length; i++)
        _instance.colors[i].color.toARGB32(): i,
    };
    return cache[argb] ?? -1;
  }

  static const List<StoryColor> defaultColors = [
    StoryColor(name: 'White', color: Colors.white),
    StoryColor(name: 'Black', color: Colors.black),
  ];

  static const List<StoryFont> defaultFonts = [
    StoryFont(name: 'Inter', styleBuilder: _buildStyle),
  ];
}
