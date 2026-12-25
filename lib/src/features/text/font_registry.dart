import 'package:flutter/material.dart';

/// Descriptor for a font family in the Story Editor.
class FontDefinition {
  final String id;
  final String name;
  final String? fontFamily;
  final TextStyle Function(TextStyle baseStyle)? styleBuilder;

  const FontDefinition({
    required this.id,
    required this.name,
    this.fontFamily,
    this.styleBuilder,
  });

  TextStyle apply(TextStyle base) {
    if (styleBuilder != null) {
      return styleBuilder!(base);
    }
    if (fontFamily != null) {
      return base.copyWith(fontFamily: fontFamily);
    }
    return base;
  }
}

/// Central Font Registry with default curated fonts and dynamic loading capability.
class FontRegistry {
  static final FontRegistry instance = FontRegistry._internal();

  FontRegistry._internal() {
    _registerDefaultFonts();
  }

  final Map<String, FontDefinition> _fonts = {};

  List<FontDefinition> get allFonts => _fonts.values.toList();

  FontDefinition? getFont(String id) => _fonts[id];

  void register(FontDefinition font) {
    _fonts[font.id] = font;
  }

  void unregister(String id) {
    _fonts.remove(id);
  }

  void _registerDefaultFonts() {
    register(const FontDefinition(
      id: 'modern',
      name: 'Modern',
      fontFamily: 'Inter',
    ));
    register(const FontDefinition(
      id: 'classic',
      name: 'Classic',
      fontFamily: 'AbrilFatface',
    ));
    register(const FontDefinition(
      id: 'bold',
      name: 'Headline',
      fontFamily: 'BebasNeue',
    ));
    register(const FontDefinition(
      id: 'script',
      name: 'Script',
      fontFamily: 'DancingScript',
    ));
    register(const FontDefinition(
      id: 'marker',
      name: 'Marker',
      fontFamily: 'KolkerBrush',
    ));
    register(const FontDefinition(
      id: 'rebel',
      name: 'Rebel',
      fontFamily: 'ProtestRevolution',
    ));
    register(const FontDefinition(
      id: 'strike',
      name: 'Strike',
      fontFamily: 'ProtestStrike',
    ));
    register(const FontDefinition(
      id: 'shadow',
      name: 'Shadow',
      fontFamily: 'RubikDoodleShadow',
    ));
    register(const FontDefinition(
      id: 'glitch',
      name: 'Glitch',
      fontFamily: 'RubikGlitchPop',
    ));
    register(const FontDefinition(
      id: 'neon',
      name: 'Tokyo Neon',
      fontFamily: 'ZenTokyoZoo',
    ));
  }
}
