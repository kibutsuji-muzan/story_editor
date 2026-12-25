import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';
import '../../widgets/story_sticker_surface.dart';

class PollsLayer extends EditorLayer {
  static const int minOptions = 2;
  static const int maxOptions = 6;

  final String question;
  final List<String> options;
  final StoryWidgetTheme style;

  PollsLayer({
    required super.id,
    super.transform,
    this.question = 'Ask a question',
    List<String>? options,
    String option1 = 'Yes',
    String option2 = 'No',
    this.style = StoryWidgetTheme.light,
  })  : options = List.unmodifiable(
          _normalizeOptions(options ?? [option1, option2]),
        ),
        super(type: LayerType.polls);

  String get option1 => options.isNotEmpty ? options[0] : 'Yes';
  String get option2 => options.length > 1 ? options[1] : 'No';

  static List<String> _normalizeOptions(List<String> raw) {
    final cleaned = raw.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (cleaned.length < minOptions) {
      if (cleaned.isEmpty) return const ['Yes', 'No'];
      return [cleaned.first, 'No'];
    }
    if (cleaned.length > maxOptions) {
      return cleaned.sublist(0, maxOptions);
    }
    return cleaned;
  }

  @override
  PollsLayer copyWith({
    String? id,
    TransformData? transform,
    String? question,
    List<String>? options,
    String? option1,
    String? option2,
    StoryWidgetTheme? style,
  }) {
    final nextOptions = options ??
        ((option1 != null || option2 != null)
            ? [
                option1 ?? this.option1,
                option2 ?? this.option2,
                if (this.options.length > 2) ...this.options.sublist(2),
              ]
            : this.options);
    return PollsLayer(
      id: id ?? this.id,
      transform: transform ?? this.transform,
      question: question ?? this.question,
      options: nextOptions,
      style: style ?? this.style,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'widget': 'polls',
      'key': id,
      'question': question,
      'options': options,
      'option1': option1,
      'option2': option2,
      'style': style.name,
      'position': transform.toList(),
    };
  }

  factory PollsLayer.fromJson(Map<String, dynamic> json) {
    final styleName = json['style']?.toString();
    final style = StoryWidgetTheme.values.firstWhere(
      (s) => s.name == styleName,
      orElse: () => StoryWidgetTheme.light,
    );
    final rawList = json['options'];
    final parsedOptions = rawList is List
        ? rawList.map((e) => e.toString()).toList()
        : <String>[
            json['option1']?.toString() ?? 'Yes',
            json['option2']?.toString() ?? 'No',
          ];
    return PollsLayer(
      id: json['key']?.toString() ?? '',
      transform: json['position'] != null
          ? TransformData.fromList(json['position'])
          : TransformData(),
      question: json['question']?.toString() ?? 'Ask a question',
      options: parsedOptions,
      style: style,
    );
  }
}
