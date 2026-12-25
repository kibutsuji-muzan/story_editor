import 'dart:convert';
import '../media/media_asset.dart';

/// Versioned Story Document Schema.
class StoryDocument {
  static const int currentSchemaVersion = 1;

  final int version;
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final double canvasWidth;
  final double canvasHeight;
  final double aspectRatio;
  final int? backgroundColor;
  final List<int>? backgroundGradient;
  final MediaAsset? backgroundMedia;
  final List<Map<String, dynamic>> elements;
  final String? filterId;
  final String? effectId;
  final Map<String, dynamic>? audio;
  final Map<String, dynamic> metadata;

  const StoryDocument({
    this.version = currentSchemaVersion,
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.canvasWidth = 1080.0,
    this.canvasHeight = 1920.0,
    this.aspectRatio = 9 / 16,
    this.backgroundColor,
    this.backgroundGradient,
    this.backgroundMedia,
    this.elements = const [],
    this.filterId,
    this.effectId,
    this.audio,
    this.metadata = const {},
  });

  /// Factory for a blank story document.
  factory StoryDocument.empty({MediaAsset? background}) {
    final now = DateTime.now();
    return StoryDocument(
      id: 'story_${now.millisecondsSinceEpoch}',
      createdAt: now,
      updatedAt: now,
      backgroundMedia: background,
    );
  }

  /// Serialize to JSON.
  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'id': id,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'canvas': {
        'width': canvasWidth,
        'height': canvasHeight,
        'aspectRatio': aspectRatio,
        'backgroundColor': backgroundColor,
        'backgroundGradient': backgroundGradient,
        'backgroundMedia': backgroundMedia?.toJson(),
      },
      'elements': elements,
      'filterId': filterId,
      'effectId': effectId,
      'audio': audio,
      'metadata': metadata,
    };
  }

  String toJsonString() => jsonEncode(toJson());

  /// Deserialize from JSON with automatic migration.
  factory StoryDocument.fromJson(Map<String, dynamic> rawJson) {
    final migratedJson = migrateStoryDocument(rawJson);

    final canvas = migratedJson['canvas'] as Map<String, dynamic>? ?? {};
    final bgMediaJson = canvas['backgroundMedia'] as Map<String, dynamic>?;

    return StoryDocument(
      version: migratedJson['version'] as int? ?? currentSchemaVersion,
      id: migratedJson['id'] as String? ?? 'doc_${DateTime.now().millisecondsSinceEpoch}',
      createdAt: migratedJson['createdAt'] != null
          ? DateTime.tryParse(migratedJson['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: migratedJson['updatedAt'] != null
          ? DateTime.tryParse(migratedJson['updatedAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      canvasWidth: (canvas['width'] as num?)?.toDouble() ?? 1080.0,
      canvasHeight: (canvas['height'] as num?)?.toDouble() ?? 1920.0,
      aspectRatio: (canvas['aspectRatio'] as num?)?.toDouble() ?? 9 / 16,
      backgroundColor: canvas['backgroundColor'] as int?,
      backgroundGradient: (canvas['backgroundGradient'] as List<dynamic>?)
          ?.map((e) => e as int)
          .toList(),
      backgroundMedia: bgMediaJson != null ? MediaAsset.fromJson(bgMediaJson) : null,
      elements: (migratedJson['elements'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          [],
      filterId: migratedJson['filterId'] as String?,
      effectId: migratedJson['effectId'] as String?,
      audio: migratedJson['audio'] as Map<String, dynamic>?,
      metadata: migratedJson['metadata'] as Map<String, dynamic>? ?? {},
    );
  }

  StoryDocument copyWith({
    int? version,
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    double? canvasWidth,
    double? canvasHeight,
    double? aspectRatio,
    int? backgroundColor,
    List<int>? backgroundGradient,
    MediaAsset? backgroundMedia,
    List<Map<String, dynamic>>? elements,
    String? filterId,
    String? effectId,
    Map<String, dynamic>? audio,
    Map<String, dynamic>? metadata,
  }) {
    return StoryDocument(
      version: version ?? this.version,
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      canvasWidth: canvasWidth ?? this.canvasWidth,
      canvasHeight: canvasHeight ?? this.canvasHeight,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      backgroundGradient: backgroundGradient ?? this.backgroundGradient,
      backgroundMedia: backgroundMedia ?? this.backgroundMedia,
      elements: elements ?? this.elements,
      filterId: filterId ?? this.filterId,
      effectId: effectId ?? this.effectId,
      audio: audio ?? this.audio,
      metadata: metadata ?? this.metadata,
    );
  }
}

/// Migration pipeline for story document schema evolution across versions.
Map<String, dynamic> migrateStoryDocument(Map<String, dynamic> json) {
  var doc = Map<String, dynamic>.from(json);
  final version = doc['version'] as int? ?? 0;

  // Schema v0 to v1 migration
  if (version < 1) {
    // If old format had 'layers' at root, map to 'elements'
    if (doc.containsKey('layers') && !doc.containsKey('elements')) {
      doc['elements'] = doc['layers'];
    }
    // If background was a string/source at root, wrap into canvas
    if (!doc.containsKey('canvas')) {
      doc['canvas'] = {
        'width': 1080.0,
        'height': 1920.0,
        'aspectRatio': 9 / 16,
      };
    }
    doc['version'] = 1;
  }

  return doc;
}
