import 'package:flutter/material.dart';
import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';

/// Brush types for drawing.
enum DrawingBrushType {
  pen,
  marker,
  neon,
  eraser,
}

/// A single point in a drawn stroke.
class DrawingPoint {
  final double x;
  final double y;

  const DrawingPoint(this.x, this.y);

  Offset toOffset() => Offset(x, y);

  Map<String, dynamic> toJson() => {'x': x, 'y': y};
  factory DrawingPoint.fromJson(Map<String, dynamic> json) =>
      DrawingPoint((json['x'] as num).toDouble(), (json['y'] as num).toDouble());
}

/// A vector stroke path.
class DrawingPath {
  final List<DrawingPoint> points;
  final int colorValue;
  final double strokeWidth;
  final double opacity;
  final DrawingBrushType brushType;

  DrawingPath({
    required this.points,
    required this.colorValue,
    this.strokeWidth = 4.0,
    this.opacity = 1.0,
    this.brushType = DrawingBrushType.pen,
  });

  Color get color => Color(colorValue).withValues(alpha: opacity);

  Map<String, dynamic> toJson() => {
        'points': points.map((p) => p.toJson()).toList(),
        'color': colorValue,
        'strokeWidth': strokeWidth,
        'opacity': opacity,
        'brushType': brushType.name,
      };

  factory DrawingPath.fromJson(Map<String, dynamic> json) {
    return DrawingPath(
      points: (json['points'] as List<dynamic>?)
              ?.map((p) => DrawingPoint.fromJson(p as Map<String, dynamic>))
              .toList() ??
          [],
      colorValue: json['color'] as int? ?? 0xFFFFFFFF,
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 4.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      brushType: DrawingBrushType.values.firstWhere(
        (b) => b.name == json['brushType'],
        orElse: () => DrawingBrushType.pen,
      ),
    );
  }
}

/// Editor layer representing vector drawings on the Story Canvas.
class DrawingLayer extends EditorLayer {
  final List<DrawingPath> paths;

  DrawingLayer({
    required super.id,
    required this.paths,
    super.transform,
  }) : super(type: LayerType.drawing);

  @override
  DrawingLayer copyWith({
    String? id,
    List<DrawingPath>? paths,
    TransformData? transform,
  }) {
    return DrawingLayer(
      id: id ?? this.id,
      paths: paths ?? this.paths,
      transform: transform ?? this.transform,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': 'drawing',
        'paths': paths.map((p) => p.toJson()).toList(),
        'transform': transform.toJson(),
      };

  factory DrawingLayer.fromJson(Map<String, dynamic> json) {
    return DrawingLayer(
      id: json['id'] as String,
      paths: (json['paths'] as List<dynamic>?)
              ?.map((p) => DrawingPath.fromJson(p as Map<String, dynamic>))
              .toList() ??
          [],
      transform: json['transform'] != null
          ? TransformData.fromJson(json['transform'] as Map<String, dynamic>)
          : TransformData(),
    );
  }
}

/// Custom painter for rendering vector drawing paths with Pen, Marker, Neon Glow, and Eraser support.
class DrawingPainter extends CustomPainter {
  final List<DrawingPath> paths;
  /// Optional in-progress stroke drawn without copying [paths] on every pointer-move frame.
  final DrawingPath? activePath;

  DrawingPainter({required this.paths, this.activePath});

  @override
  void paint(Canvas canvas, Size size) {
    for (final pathData in paths) {
      _paintOne(canvas, pathData);
    }
    final active = activePath;
    if (active != null) {
      _paintOne(canvas, active);
    }
  }

  void _paintOne(Canvas canvas, DrawingPath pathData) {
    if (pathData.points.length < 2) return;
    switch (pathData.brushType) {
      case DrawingBrushType.pen:
        _drawPen(canvas, pathData);
      case DrawingBrushType.marker:
        _drawMarker(canvas, pathData);
      case DrawingBrushType.neon:
        _drawNeon(canvas, pathData);
      case DrawingBrushType.eraser:
        _drawEraser(canvas, pathData);
    }
  }

  void _drawPen(Canvas canvas, DrawingPath pathData) {
    final paint = Paint()
      ..color = pathData.color
      ..strokeWidth = pathData.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = _buildPath(pathData.points);
    canvas.drawPath(path, paint);
  }

  void _drawMarker(Canvas canvas, DrawingPath pathData) {
    final paint = Paint()
      ..color = pathData.color.withValues(alpha: 0.5)
      ..strokeWidth = pathData.strokeWidth * 2.2
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter
      ..style = PaintingStyle.stroke;

    final path = _buildPath(pathData.points);
    canvas.drawPath(path, paint);
  }

  void _drawNeon(Canvas canvas, DrawingPath pathData) {
    // 1. Outer Glow
    final glowPaint = Paint()
      ..color = pathData.color.withValues(alpha: 0.6)
      ..strokeWidth = pathData.strokeWidth * 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    // 2. Inner Bright Core
    final corePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = pathData.strokeWidth * 0.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = _buildPath(pathData.points);
    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, corePaint);
  }

  void _drawEraser(Canvas canvas, DrawingPath pathData) {
    final paint = Paint()
      ..blendMode = BlendMode.clear
      ..strokeWidth = pathData.strokeWidth * 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = _buildPath(pathData.points);
    canvas.drawPath(path, paint);
  }

  Path _buildPath(List<DrawingPoint> points) {
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].x, points[i].y);
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant DrawingPainter oldDelegate) => true;
}
