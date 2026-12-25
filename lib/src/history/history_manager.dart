import 'package:flutter/foundation.dart';
import 'package:story_editor/src/core/controllers/story_editor_controller.dart';
import 'editor_command.dart';
import '../events/event_bus.dart';

/// Manages undo and redo command stacks with history limits and event broadcasting.
class HistoryManager extends ChangeNotifier {
  final int maxHistoryLength;
  final List<EditorCommand> _undoStack = [];
  final List<EditorCommand> _redoStack = [];

  HistoryManager({this.maxHistoryLength = 50});

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  List<EditorCommand> get undoStack => List.unmodifiable(_undoStack);
  List<EditorCommand> get redoStack => List.unmodifiable(_redoStack);

  /// Execute and push a command to the history stack.
  void execute(EditorCommand command, StoryEditorController controller) {
    command.execute(controller);
    _undoStack.add(command);
    if (_undoStack.length > maxHistoryLength) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
    _notifyHistoryChanged('execute: ${command.description}');
  }

  /// Push an already executed command into history.
  void pushExecuted(EditorCommand command) {
    _undoStack.add(command);
    if (_undoStack.length > maxHistoryLength) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
    _notifyHistoryChanged('push: ${command.description}');
  }

  /// Undo the last command.
  void undo(StoryEditorController controller) {
    if (!canUndo) return;
    final command = _undoStack.removeLast();
    command.undo(controller);
    _redoStack.add(command);
    _notifyHistoryChanged('undo: ${command.description}');
  }

  /// Redo the last undone command.
  void redo(StoryEditorController controller) {
    if (!canRedo) return;
    final command = _redoStack.removeLast();
    command.redo(controller);
    _undoStack.add(command);
    _notifyHistoryChanged('redo: ${command.description}');
  }

  /// Clear both undo and redo stacks.
  void clear() {
    _undoStack.clear();
    _redoStack.clear();
    _notifyHistoryChanged('clear');
  }

  void _notifyHistoryChanged(String action) {
    notifyListeners();
    EventBus.global.emit(
      HistoryChangedEvent(
        canUndo: canUndo,
        canRedo: canRedo,
        action: action,
      ),
    );
  }
}
