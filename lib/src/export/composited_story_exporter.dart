import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../core/controllers/story_editor_controller.dart';
import '../core/models/editor_extensions.dart';
import '../core/models/media_source.dart';
import '../core/services/serialization_service.dart';
import '../plugins/plugin_registry.dart';
import '../ui/export/export_settings_sheet.dart';

/// Host-supplied native/FFmpeg encoder invoked with a complete [ExportCompositionPlan].
typedef VideoEncoderCallback = Future<StoryExportResult> Function(
  ExportCompositionPlan plan,
  void Function(double progress)? onProgress,
);

/// Structured description of a story export handed to native or FFmpeg encoders
/// when compositing video formats (`MP4`, `MOV`).
class ExportCompositionPlan {
  final String format;
  final double quality;
  final String? filterId;
  final String? effectId;
  final String? backgroundType;
  final String? backgroundRef;
  final String projectJsonPath;
  final int layerCount;
  final String planPath;

  const ExportCompositionPlan({
    required this.format,
    required this.quality,
    this.filterId,
    this.effectId,
    this.backgroundType,
    this.backgroundRef,
    required this.projectJsonPath,
    required this.layerCount,
    required this.planPath,
  });

  Map<String, dynamic> toJson() => {
        'format': format,
        'quality': quality,
        'filterId': filterId,
        'effectId': effectId,
        'backgroundType': backgroundType,
        'backgroundRef': backgroundRef,
        'projectJsonPath': projectJsonPath,
        'layerCount': layerCount,
      };
}

/// Default zero-dependency [StoryExporter] backed by Flutter's offscreen
/// [RenderRepaintBoundary] for composited PNG snapshots, [SerializationService]
/// for editable `.story.json` projects, and [ExportCompositionPlan] + optional
/// [videoEncoder] for MP4/MOV video output.
class CompositedStoryExporter implements StoryExporter {
  final GlobalKey? captureKey;
  final double pixelRatio;
  final Directory? outputDirectory;
  final PluginRegistry? pluginRegistry;
  final VideoEncoderCallback? videoEncoder;

  const CompositedStoryExporter({
    this.captureKey,
    this.pixelRatio = 2.0,
    this.outputDirectory,
    this.pluginRegistry,
    this.videoEncoder,
  });

  @override
  Future<StoryExportResult> exportStory({
    required StoryEditorController controller,
    required StoryExportOptions options,
    String? filterId,
    String? effectId,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(0.1);
    final dir = outputDirectory ?? await getApplicationDocumentsDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final projectJsonPath = '${dir.path}/story_$stamp.story.json';

    Future<void> writeProjectJson() async {
      final json = SerializationService.serializeState(
        layers: controller.layers,
        registry: pluginRegistry,
      );
      await File(projectJsonPath).writeAsString(json);
    }

    if (options.exportAsProjectOnly) {
      await writeProjectJson();
      onProgress?.call(1.0);
      return StoryExportResult.ok(
        outputPath: projectJsonPath,
        mimeType: 'application/json',
      );
    }

    final format = options.format.toUpperCase();
    if (format == 'PNG') {
      final boundary =
          captureKey?.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        return const StoryExportResult.failure(
          'No RepaintBoundary attached for PNG compositing.',
        );
      }
      onProgress?.call(0.4);
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) {
        return const StoryExportResult.failure('Failed to encode PNG bytes.');
      }
      final pngPath = '${dir.path}/story_$stamp.png';
      await File(pngPath).writeAsBytes(bytes.buffer.asUint8List());
      if (options.saveEditableProject) {
        await writeProjectJson();
      }
      onProgress?.call(1.0);
      return StoryExportResult.ok(outputPath: pngPath, mimeType: 'image/png');
    }

    // Video & non-PNG raster formats: write an honest composition plan + editable
    // project so host FFmpeg/native encoders can composite every layer cleanly.
    await writeProjectJson();
    final bg = controller.state.background;
    final planPath = '${dir.path}/story_$stamp.composition.json';
    final plan = ExportCompositionPlan(
      format: format,
      quality: options.quality,
      filterId: filterId,
      effectId: effectId,
      backgroundType: bg?.type.name,
      backgroundRef: switch (bg) {
        FileMediaSource f => f.file.path,
        NetworkMediaSource n => n.url,
        AssetMediaSource a => a.path,
        _ => null,
      },
      projectJsonPath: projectJsonPath,
      layerCount: controller.layers.length,
      planPath: planPath,
    );
    await File(planPath).writeAsString(jsonEncode(plan.toJson()));
    onProgress?.call(0.5);

    if (videoEncoder != null) {
      return videoEncoder!(plan, onProgress);
    }

    return StoryExportResult.failure(
      '$format encoding requires a host videoEncoder (e.g. FFmpeg). '
      'Saved composition plan to $planPath',
    );
  }
}
