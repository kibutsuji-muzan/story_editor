import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';

enum LocationPillStyle { darkGlass, light, amber }

/// Interactive location tag layer (coordinates optional; works offline via manual label).
class LocationLayer extends EditorLayer {
  final String label;
  final double? latitude;
  final double? longitude;
  final LocationPillStyle style;

  LocationLayer({
    required super.id,
    required this.label,
    this.latitude,
    this.longitude,
    this.style = LocationPillStyle.darkGlass,
    super.transform,
  }) : super(type: LayerType.location);

  @override
  LocationLayer copyWith({
    String? id,
    String? label,
    double? latitude,
    double? longitude,
    LocationPillStyle? style,
    TransformData? transform,
  }) {
    return LocationLayer(
      id: id ?? this.id,
      label: label ?? this.label,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      style: style ?? this.style,
      transform: transform ?? this.transform,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'widget': 'location',
      'label': label,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'style': style.name,
      'transform': transform.toJson(),
    };
  }

  factory LocationLayer.fromJson(Map<String, dynamic> json) {
    final styleName = json['style']?.toString();
    final style = LocationPillStyle.values.firstWhere(
      (s) => s.name == styleName,
      orElse: () => LocationPillStyle.darkGlass,
    );
    return LocationLayer(
      id: json['id']?.toString() ?? '',
      label: json['label']?.toString() ?? 'Location',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      style: style,
      transform: json['transform'] is Map<String, dynamic>
          ? TransformData.fromJson(json['transform'] as Map<String, dynamic>)
          : TransformData(),
    );
  }
}
