import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';

/// Representation of a color filter.
class StoryFilter {
  final String id;
  final String name;
  final List<double>? matrix; // 4x5 ColorMatrix (20 values)
  final Color previewColor;

  const StoryFilter({
    required this.id,
    required this.name,
    this.matrix,
    this.previewColor = Colors.grey,
  });

  static const List<double> _identityMatrix = [
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0,
  ];

  /// Apply this filter to a widget child at full intensity.
  Widget apply(Widget child) => applyWithIntensity(child, 1.0);

  /// Interpolates the filter's 4x5 matrix against identity for live intensity sliders.
  Widget applyWithIntensity(Widget child, double intensity) {
    final t = intensity.clamp(0.0, 1.0);
    if (matrix == null || t <= 0.0) return child;
    final blended = t >= 1.0
        ? matrix!
        : List<double>.generate(
            20,
            (i) => lerpDouble(_identityMatrix[i], matrix![i], t) ?? matrix![i],
          );
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(blended),
      child: child,
    );
  }
}

/// Filter pipeline with curated presets and dynamic registry.
class FilterPipeline {
  static final FilterPipeline instance = FilterPipeline._internal();

  FilterPipeline._internal() {
    _registerDefaultFilters();
  }

  final Map<String, StoryFilter> _filters = {};

  List<StoryFilter> get allFilters => _filters.values.toList();

  StoryFilter? getFilter(String id) => _filters[id];

  void register(StoryFilter filter) {
    _filters[filter.id] = filter;
  }

  void unregister(String id) {
    _filters.remove(id);
  }

  void _registerDefaultFilters() {
    register(const StoryFilter(
      id: 'normal',
      name: 'Normal',
      previewColor: Colors.white,
    ));

    // Clarendon: Vibrant contrast & cool highlights
    register(const StoryFilter(
      id: 'clarendon',
      name: 'Clarendon',
      previewColor: Color(0xFF3498DB),
      matrix: [
        1.2, 0.0, 0.0, 0.0, -10.0,
        0.0, 1.2, 0.0, 0.0, -10.0,
        0.0, 0.0, 1.3, 0.0, 5.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ],
    ));

    // Juno: Warm, saturated, punchy greens and reds
    register(const StoryFilter(
      id: 'juno',
      name: 'Juno',
      previewColor: Color(0xFFE67E22),
      matrix: [
        1.25, 0.0, 0.0, 0.0, 5.0,
        0.0, 1.15, 0.0, 0.0, 0.0,
        0.0, 0.0, 0.9, 0.0, -5.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ],
    ));

    // Valencia: Soft warm vintage glow
    register(const StoryFilter(
      id: 'valencia',
      name: 'Valencia',
      previewColor: Color(0xFFF39C12),
      matrix: [
        1.1, 0.05, 0.0, 0.0, 10.0,
        0.05, 1.05, 0.0, 0.0, 5.0,
        0.0, 0.0, 0.85, 0.0, 5.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ],
    ));

    // Ludwig: Cool tones with deep shadows
    register(const StoryFilter(
      id: 'ludwig',
      name: 'Ludwig',
      previewColor: Color(0xFF1ABC9C),
      matrix: [
        0.95, 0.0, 0.0, 0.0, 0.0,
        0.0, 1.05, 0.0, 0.0, 0.0,
        0.0, 0.0, 1.15, 0.0, 10.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ],
    ));

    // Sepia: Golden vintage nostalgic tone
    register(const StoryFilter(
      id: 'sepia',
      name: 'Sepia',
      previewColor: Color(0xFF795548),
      matrix: [
        0.393, 0.769, 0.189, 0.0, 0.0,
        0.349, 0.686, 0.168, 0.0, 0.0,
        0.272, 0.534, 0.131, 0.0, 0.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ],
    ));

    // Monochrome: Crisp B&W
    register(const StoryFilter(
      id: 'monochrome',
      name: 'B&W',
      previewColor: Color(0xFF2C3E50),
      matrix: [
        0.33, 0.59, 0.11, 0.0, 0.0,
        0.33, 0.59, 0.11, 0.0, 0.0,
        0.33, 0.59, 0.11, 0.0, 0.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ],
    ));

    // Cyberpunk: Neon Cyan and Magenta vibrancy
    register(const StoryFilter(
      id: 'cyberpunk',
      name: 'Cyberpunk',
      previewColor: Color(0xFF9B59B6),
      matrix: [
        1.4, 0.0, 0.2, 0.0, 20.0,
        0.0, 0.9, 0.2, 0.0, -10.0,
        0.3, 0.1, 1.5, 0.0, 30.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ],
    ));

    // Dramatic: High contrast deep noir
    register(const StoryFilter(
      id: 'dramatic',
      name: 'Dramatic',
      previewColor: Color(0xFF1E272C),
      matrix: [
        1.4, 0.0, 0.0, 0.0, -25.0,
        0.0, 1.4, 0.0, 0.0, -25.0,
        0.0, 0.0, 1.4, 0.0, -25.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ],
    ));

    // Sunset: Golden peach tones
    register(const StoryFilter(
      id: 'sunset',
      name: 'Sunset',
      previewColor: Color(0xFFFF6B6B),
      matrix: [
        1.3, 0.0, 0.0, 0.0, 15.0,
        0.0, 1.0, 0.0, 0.0, 5.0,
        0.0, 0.0, 0.8, 0.0, -10.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ],
    ));
  }
}
