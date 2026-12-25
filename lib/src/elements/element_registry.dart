import 'package:flutter/widgets.dart';
import 'story_element.dart';

typedef ElementWidgetBuilder = Widget Function(
  BuildContext context,
  StoryElement element,
);

/// Central registry for custom and addon story elements.
class ElementRegistry {
  static final ElementRegistry instance = ElementRegistry();

  final Map<String, ElementWidgetBuilder> _builders = {};

  void register(String type, ElementWidgetBuilder builder) {
    _builders[type] = builder;
  }

  void unregister(String type) {
    _builders.remove(type);
  }

  bool isRegistered(String type) => _builders.containsKey(type);

  Widget? buildElement(BuildContext context, StoryElement element) {
    final builder = _builders[element.type];
    if (builder != null) {
      return builder(context, element);
    }
    return null;
  }
}
