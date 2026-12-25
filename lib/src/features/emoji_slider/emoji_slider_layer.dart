import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';
import '../../widgets/story_sticker_surface.dart';

class EmojiSliderLayer extends EditorLayer {
  final String prompt;
  final String emoji;
  final double value;
  final StoryWidgetTheme style;

  EmojiSliderLayer({
    required super.id,
    super.transform,
    this.prompt = 'How much?',
    this.emoji = '🔥',
    double value = 0.5,
    this.style = StoryWidgetTheme.light,
  })  : value = value.clamp(0.0, 1.0),
        super(type: LayerType.emojiSlider);

  @override
  EmojiSliderLayer copyWith({
    String? id,
    TransformData? transform,
    String? prompt,
    String? emoji,
    double? value,
    StoryWidgetTheme? style,
  }) {
    return EmojiSliderLayer(
      id: id ?? this.id,
      transform: transform ?? this.transform,
      prompt: prompt ?? this.prompt,
      emoji: emoji ?? this.emoji,
      value: value ?? this.value,
      style: style ?? this.style,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'widget': 'emoji_slider',
        'key': id,
        'prompt': prompt,
        'emoji': emoji,
        'value': value,
        'style': style.name,
        'position': transform.toList(),
      };

  factory EmojiSliderLayer.fromJson(Map<String, dynamic> json) {
    final styleName = json['style']?.toString();
    final style = StoryWidgetTheme.values.firstWhere(
      (s) => s.name == styleName,
      orElse: () => StoryWidgetTheme.light,
    );
    return EmojiSliderLayer(
      id: json['key']?.toString() ?? '',
      transform: json['position'] != null
          ? TransformData.fromList(json['position'])
          : TransformData(),
      prompt: json['prompt']?.toString() ?? 'How much?',
      emoji: json['emoji']?.toString() ?? '🔥',
      value: (json['value'] as num?)?.toDouble() ?? 0.5,
      style: style,
    );
  }
}
