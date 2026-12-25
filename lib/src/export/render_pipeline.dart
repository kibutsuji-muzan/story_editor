import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../core/models/editor_state.dart';
import '../core/models/media_source.dart';
import '../core/services/serialization_service.dart';
import 'image_exporter.dart';
import 'video_exporter.dart';

/// Fixed export pipeline that returns a real persisted output directory/project file
/// (no longer deletes the workspace and returns a non-existent ZIP path).
class RenderPipeline {
  const RenderPipeline();

  Future<File> exportStory({
    required EditorState state,
    bool includeAudio = true,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final exportDir = await Directory(
      '${tempDir.path}/story_export_${DateTime.now().millisecondsSinceEpoch}',
    ).create(recursive: true);

    try {
      final isVideo = state.background?.type == MediaType.video;
      if (state.background != null) {
        if (isVideo) {
          await VideoExporter(includeAudio: includeAudio)
              .export(state, outputDirectory: exportDir);
        } else {
          await const ImageExporter()
              .export(state, outputDirectory: exportDir);
        }
      }

      final jsonFile = File('${exportDir.path}/data.json');
      final serializedJson = SerializationService.serializeState(
        layers: state.layers,
      );
      await jsonFile.writeAsString(serializedJson);
      return jsonFile;
    } catch (e) {
      if (await exportDir.exists()) {
        await exportDir.delete(recursive: true);
      }
      rethrow;
    }
  }
}
