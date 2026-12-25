import '../core/models/editor_layer.dart';
import '../core/models/transform_data.dart';

/// Normalized element model for resolution-independent story canvas rendering.
class StoryElement {
  final String id;
  final String type;
  final double x; // 0.0 to 1.0 normalized canvas X
  final double y; // 0.0 to 1.0 normalized canvas Y
  final double width; // 0.0 to 1.0 normalized canvas width
  final double height; // 0.0 to 1.0 normalized canvas height
  final double rotation; // In radians
  final double scale;
  final double opacity;
  final int zIndex;
  final bool locked;
  final bool hidden;
  final Map<String, dynamic> data;

  const StoryElement({
    required this.id,
    required this.type,
    this.x = 0.5,
    this.y = 0.5,
    this.width = 0.3,
    this.height = 0.1,
    this.rotation = 0.0,
    this.scale = 1.0,
    this.opacity = 1.0,
    this.zIndex = 0,
    this.locked = false,
    this.hidden = false,
    this.data = const {},
  });

  /// Convert to EditorLayer
  EditorLayer toEditorLayer() {
    return CustomStoryLayer(
      id: id,
      customType: type,
      element: this,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      'rotation': rotation,
      'scale': scale,
      'opacity': opacity,
      'zIndex': zIndex,
      'locked': locked,
      'hidden': hidden,
      'data': data,
    };
  }

  factory StoryElement.fromJson(Map<String, dynamic> json) {
    return StoryElement(
      id: json['id'] as String? ?? 'el_${DateTime.now().millisecondsSinceEpoch}',
      type: json['type'] as String? ?? 'custom',
      x: (json['x'] as num?)?.toDouble() ?? 0.5,
      y: (json['y'] as num?)?.toDouble() ?? 0.5,
      width: (json['width'] as num?)?.toDouble() ?? 0.3,
      height: (json['height'] as num?)?.toDouble() ?? 0.1,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      zIndex: json['zIndex'] as int? ?? 0,
      locked: json['locked'] as bool? ?? false,
      hidden: json['hidden'] as bool? ?? false,
      data: json['data'] as Map<String, dynamic>? ?? {},
    );
  }

  StoryElement copyWith({
    String? id,
    String? type,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    double? scale,
    double? opacity,
    int? zIndex,
    bool? locked,
    bool? hidden,
    Map<String, dynamic>? data,
  }) {
    return StoryElement(
      id: id ?? this.id,
      type: type ?? this.type,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      rotation: rotation ?? this.rotation,
      scale: scale ?? this.scale,
      opacity: opacity ?? this.opacity,
      zIndex: zIndex ?? this.zIndex,
      locked: locked ?? this.locked,
      hidden: hidden ?? this.hidden,
      data: data ?? this.data,
    );
  }
}

/// Bridge layer representing a generic/custom StoryElement within the EditorLayer hierarchy.
class CustomStoryLayer extends EditorLayer {
  final String customType;
  final StoryElement element;

  CustomStoryLayer({
    required super.id,
    required this.customType,
    required this.element,
    super.transform,
  }) : super(type: LayerType.custom);

  @override
  CustomStoryLayer copyWith({
    String? id,
    String? customType,
    StoryElement? element,
    TransformData? transform,
  }) {
    return CustomStoryLayer(
      id: id ?? this.id,
      customType: customType ?? this.customType,
      element: element ?? this.element,
      transform: transform ?? this.transform,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'widget': 'custom',
      'customType': customType,
      'element': element.toJson(),
      'transform': transform.toJson(),
    };
  }

  factory CustomStoryLayer.fromJson(Map<String, dynamic> json) {
    return CustomStoryLayer(
      id: json['id'] as String,
      customType: json['customType'] as String? ?? 'custom',
      element: StoryElement.fromJson(json['element'] as Map<String, dynamic>),
      transform: json['transform'] != null
          ? TransformData.fromJson(json['transform'] as Map<String, dynamic>)
          : TransformData(),
    );
  }
}
