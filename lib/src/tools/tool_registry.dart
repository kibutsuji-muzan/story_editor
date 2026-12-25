import 'package:flutter/material.dart';
import '../core/controllers/story_editor_controller.dart';
import '../events/event_bus.dart';

typedef ToolActivationHandler = void Function(
  BuildContext context,
  StoryEditorController controller,
);

typedef ToolAvailabilityPredicate = bool Function(
  BuildContext context,
  StoryEditorController controller,
);

/// Descriptor for a modular editor tool.
class EditorTool {
  final String id;
  final String name;
  final IconData icon;
  final int priority;
  final ToolActivationHandler activate;
  final ToolAvailabilityPredicate? isAvailable;

  const EditorTool({
    required this.id,
    required this.name,
    required this.icon,
    this.priority = 10,
    required this.activate,
    this.isAvailable,
  });
}

/// Central registry managing editor tools and action bar icons.
class ToolRegistry extends ChangeNotifier {
  static final ToolRegistry instance = ToolRegistry();

  final Map<String, EditorTool> _tools = {};
  List<EditorTool>? _sortedCache;

  List<EditorTool> get allTools {
    final cached = _sortedCache;
    if (cached != null) return cached;
    final list = _tools.values.toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    _sortedCache = List.unmodifiable(list);
    return _sortedCache!;
  }

  EditorTool? getTool(String id) => _tools[id];

  void register(EditorTool tool) {
    _tools[tool.id] = tool;
    _sortedCache = null;
    notifyListeners();
  }

  void unregister(String id) {
    if (_tools.remove(id) != null) {
      _sortedCache = null;
      notifyListeners();
    }
  }

  void trigger(String id, BuildContext context, StoryEditorController controller) {
    final tool = _tools[id];
    if (tool != null) {
      EventBus.global.emit(ToolActivatedEvent(toolId: id));
      tool.activate(context, controller);
    }
  }
}
