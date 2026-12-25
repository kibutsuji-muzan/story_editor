import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';
import '../../widgets/story_sticker_surface.dart';

class QuestionLayer extends EditorLayer {
  final String prompt;
  final String hint;
  final StoryWidgetTheme style;

  QuestionLayer({
    required super.id,
    super.transform,
    this.prompt = 'Ask me anything',
    this.hint = 'Type something…',
    this.style = StoryWidgetTheme.light,
  }) : super(type: LayerType.question);

  @override
  QuestionLayer copyWith({
    String? id,
    TransformData? transform,
    String? prompt,
    String? hint,
    StoryWidgetTheme? style,
  }) {
    return QuestionLayer(
      id: id ?? this.id,
      transform: transform ?? this.transform,
      prompt: prompt ?? this.prompt,
      hint: hint ?? this.hint,
      style: style ?? this.style,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'widget': 'question',
        'key': id,
        'prompt': prompt,
        'hint': hint,
        'style': style.name,
        'position': transform.toList(),
      };

  factory QuestionLayer.fromJson(Map<String, dynamic> json) {
    final styleName = json['style']?.toString();
    final style = StoryWidgetTheme.values.firstWhere(
      (s) => s.name == styleName,
      orElse: () => StoryWidgetTheme.light,
    );
    return QuestionLayer(
      id: json['key']?.toString() ?? '',
      transform: json['position'] != null
          ? TransformData.fromList(json['position'])
          : TransformData(),
      prompt: json['prompt']?.toString() ?? 'Ask me anything',
      hint: json['hint']?.toString() ?? 'Type something…',
      style: style,
    );
  }
}
