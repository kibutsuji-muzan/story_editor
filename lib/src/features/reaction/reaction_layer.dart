import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';
import '../../widgets/story_sticker_surface.dart';

/// Single emoji reaction button layer that triggers a rising emoji burst when
/// tapped in compiled Story View.
class ReactionLayer extends EditorLayer {
  final String emoji;
  final StoryWidgetTheme style;

  ReactionLayer({
    required super.id,
    super.transform,
    this.emoji = '🔥',
    this.style = StoryWidgetTheme.dark,
  }) : super(type: LayerType.reaction);

  @override
  ReactionLayer copyWith({
    String? id,
    TransformData? transform,
    String? emoji,
    StoryWidgetTheme? style,
  }) {
    return ReactionLayer(
      id: id ?? this.id,
      transform: transform ?? this.transform,
      emoji: emoji ?? this.emoji,
      style: style ?? this.style,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'widget': 'reaction',
      'key': id,
      'emoji': emoji,
      'style': style.name,
      'position': transform.toList(),
    };
  }

  factory ReactionLayer.fromJson(Map<String, dynamic> json) {
    final styleName = json['style']?.toString();
    final style = StoryWidgetTheme.values.firstWhere(
      (s) => s.name == styleName,
      orElse: () => StoryWidgetTheme.dark,
    );
    return ReactionLayer(
      id: json['key']?.toString() ?? '',
      transform: json['position'] != null
          ? TransformData.fromList(json['position'])
          : TransformData(),
      emoji: (json['emoji']?.toString().isNotEmpty ?? false)
          ? json['emoji'].toString()
          : '🔥',
      style: style,
    );
  }
}
