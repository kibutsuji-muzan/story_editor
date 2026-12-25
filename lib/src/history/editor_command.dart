import 'package:story_editor/src/core/controllers/story_editor_controller.dart';
import 'package:story_editor/src/core/models/editor_layer.dart';
import 'package:story_editor/src/core/models/media_source.dart';

/// Abstract base class for all undoable and redoable editor commands.
abstract class EditorCommand {
  String get description;
  void execute(StoryEditorController controller);
  void undo(StoryEditorController controller);
  void redo(StoryEditorController controller) => execute(controller);
}

/// Command to add an element/layer to canvas.
class AddElementCommand extends EditorCommand {
  final EditorLayer layer;

  AddElementCommand(this.layer);

  @override
  String get description => 'Add ${layer.runtimeType}';

  @override
  void execute(StoryEditorController controller) {
    controller.addLayerWithoutHistory(layer);
  }

  @override
  void undo(StoryEditorController controller) {
    controller.removeLayer(layer.id);
  }
}

/// Command to remove an element/layer from canvas.
class RemoveElementCommand extends EditorCommand {
  final EditorLayer layer;
  final int index;

  RemoveElementCommand(this.layer, {this.index = -1});

  @override
  String get description => 'Remove ${layer.runtimeType}';

  @override
  void execute(StoryEditorController controller) {
    controller.removeLayer(layer.id);
  }

  @override
  void undo(StoryEditorController controller) {
    controller.addLayerWithoutHistory(layer);
  }
}

/// Command to update an element's data or state.
class UpdateElementCommand extends EditorCommand {
  final EditorLayer oldLayer;
  final EditorLayer newLayer;

  UpdateElementCommand({required this.oldLayer, required this.newLayer});

  @override
  String get description => 'Update ${newLayer.runtimeType}';

  @override
  void execute(StoryEditorController controller) {
    controller.updateLayerWithoutHistory(newLayer);
  }

  @override
  void undo(StoryEditorController controller) {
    controller.updateLayerWithoutHistory(oldLayer);
  }
}

/// Command to change the canvas background media.
class SetBackgroundCommand extends EditorCommand {
  final MediaSource? previousBackground;
  final MediaSource? newBackground;

  SetBackgroundCommand({
    required this.previousBackground,
    required this.newBackground,
  });

  @override
  String get description => 'Change Background';

  @override
  void execute(StoryEditorController controller) {
    if (newBackground != null) {
      controller.setBackground(newBackground!);
    }
  }

  @override
  void undo(StoryEditorController controller) {
    if (previousBackground != null) {
      controller.setBackground(previousBackground!);
    }
  }
}

/// Batched collection of commands executed atomically.
class BatchCommand extends EditorCommand {
  final List<EditorCommand> commands;
  final String batchDescription;

  BatchCommand(this.commands, {this.batchDescription = 'Batch Action'});

  @override
  String get description => batchDescription;

  @override
  void execute(StoryEditorController controller) {
    for (final cmd in commands) {
      cmd.execute(controller);
    }
  }

  @override
  void undo(StoryEditorController controller) {
    for (final cmd in commands.reversed) {
      cmd.undo(controller);
    }
  }
}
