import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('Drawing Engine & Layer Tests', () {
    test('DrawingPath and DrawingPoint serialize and deserialize correctly', () {
      final path = DrawingPath(
        points: [const DrawingPoint(10.0, 20.0), const DrawingPoint(30.0, 40.0)],
        colorValue: 0xFFFF0000,
        strokeWidth: 6.0,
        opacity: 0.8,
        brushType: DrawingBrushType.neon,
      );

      final json = path.toJson();
      expect(json['color'], 0xFFFF0000);
      expect(json['strokeWidth'], 6.0);
      expect(json['brushType'], 'neon');

      final deserialized = DrawingPath.fromJson(json);
      expect(deserialized.points.length, 2);
      expect(deserialized.points[0].x, 10.0);
      expect(deserialized.points[0].y, 20.0);
      expect(deserialized.brushType, DrawingBrushType.neon);
    });

    test('DrawingLayer serializes and deserializes cleanly', () {
      final layer = DrawingLayer(
        id: 'draw_test_1',
        paths: [
          DrawingPath(
            points: [const DrawingPoint(0, 0), const DrawingPoint(100, 100)],
            colorValue: 0xFFFFFFFF,
            brushType: DrawingBrushType.pen,
          ),
        ],
      );

      final json = layer.toJson();
      expect(json['id'], 'draw_test_1');
      expect(json['type'], 'drawing');

      final deserialized = DrawingLayer.fromJson(json);
      expect(deserialized.id, 'draw_test_1');
      expect(deserialized.paths.length, 1);
    });
  });
}
