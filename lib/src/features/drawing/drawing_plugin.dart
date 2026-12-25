import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/editor_layer.dart';
import '../../plugins/editor_plugin.dart';
import 'drawing_engine.dart';
import 'drawing_canvas_overlay.dart';

/// Plugin providing drawing tools and layer rendering for the Story Editor.
class DrawingPlugin extends EditorPlugin {
  const DrawingPlugin()
      : super(
          id: 'drawing',
          name: 'Drawing',
          icon: LucideIcons.penTool,
        );

  @override
  Set<LayerType> get supportedLayerTypes => {LayerType.drawing};

  @override
  Set<String> get supportedWidgetTypes => {'drawing'};

  @override
  EditorLayer createLayer() {
    return DrawingLayer(
      id: 'draw_${DateTime.now().millisecondsSinceEpoch}',
      paths: [],
    );
  }

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    if (layer is DrawingLayer) {
      return CustomPaint(
        size: MediaQuery.sizeOf(context),
        painter: DrawingPainter(paths: layer.paths),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  EditorLayer fromJson(Map<String, dynamic> json) {
    return DrawingLayer.fromJson(json);
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) {
    if (layer is DrawingLayer) {
      return layer.toJson();
    }
    return layer.toJson();
  }

  @override
  Future<void> onTap(BuildContext context, StoryEditorController controller) async {
    final existingDrawing = controller.layers
        .whereType<DrawingLayer>()
        .firstOrNull;

    final initialPaths = existingDrawing?.paths ?? <DrawingPath>[];

    controller.setOverlayActive(true);
    try {
      await Navigator.of(context).push(
        PageRouteBuilder(
          opaque: false,
          pageBuilder: (ctx, anim1, anim2) {
            return DrawingCanvasOverlay(
              initialPaths: initialPaths,
              onDone: (paths) {
                Navigator.of(ctx).pop();
                if (existingDrawing != null) {
                  controller.updateLayer(
                    existingDrawing.copyWith(paths: paths),
                  );
                } else if (paths.isNotEmpty) {
                  controller.addLayer(
                    DrawingLayer(
                      id: 'draw_${DateTime.now().millisecondsSinceEpoch}',
                      paths: paths,
                    ),
                  );
                }
              },
              onCancel: () => Navigator.of(ctx).pop(),
            );
          },
        ),
      );
    } finally {
      controller.setOverlayActive(false);
    }
  }
}
