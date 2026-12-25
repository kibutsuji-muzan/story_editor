import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';
import '../../widgets/story_sticker_surface.dart';

class CountdownLayer extends EditorLayer {
  final String title;
  final String targetIso; // UTC ISO-8601
  final StoryWidgetTheme style;

  CountdownLayer({
    required super.id,
    super.transform,
    this.title = 'Countdown',
    String? targetIso,
    this.style = StoryWidgetTheme.dark,
  })  : targetIso = targetIso ??
            DateTime.now().toUtc().add(const Duration(days: 1)).toIso8601String(),
        super(type: LayerType.countdown);

  /// Accurate ceiling remaining duration until [targetIso].
  Duration remainingAt([DateTime? now]) {
    final target = DateTime.tryParse(targetIso)?.toUtc();
    if (target == null) return Duration.zero;
    final current = (now ?? DateTime.now()).toUtc();
    final diffMs = target.difference(current).inMilliseconds;
    if (diffMs <= 0) return Duration.zero;
    return Duration(seconds: (diffMs / 1000).ceil());
  }

  @override
  CountdownLayer copyWith({
    String? id,
    TransformData? transform,
    String? title,
    String? targetIso,
    StoryWidgetTheme? style,
  }) {
    return CountdownLayer(
      id: id ?? this.id,
      transform: transform ?? this.transform,
      title: title ?? this.title,
      targetIso: targetIso ?? this.targetIso,
      style: style ?? this.style,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'widget': 'countdown',
        'key': id,
        'title': title,
        'targetIso': targetIso,
        'style': style.name,
        'position': transform.toList(),
      };

  factory CountdownLayer.fromJson(Map<String, dynamic> json) {
    final styleName = json['style']?.toString();
    final style = StoryWidgetTheme.values.firstWhere(
      (s) => s.name == styleName,
      orElse: () => StoryWidgetTheme.dark,
    );
    return CountdownLayer(
      id: json['key']?.toString() ?? '',
      transform: json['position'] != null
          ? TransformData.fromList(json['position'])
          : TransformData(),
      title: json['title']?.toString() ?? 'Countdown',
      targetIso: json['targetIso']?.toString(),
      style: style,
    );
  }
}
