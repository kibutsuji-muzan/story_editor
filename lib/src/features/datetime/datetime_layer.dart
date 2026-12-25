import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';
import '../../widgets/story_sticker_surface.dart';

enum DateTimeStampFormat { clock, datePill, calendarCard }

class DateTimeLayer extends EditorLayer {
  final String timestampIso;
  final DateTimeStampFormat format;
  final bool isLive;
  final StoryWidgetTheme style;

  DateTimeLayer({
    required super.id,
    super.transform,
    String? timestampIso,
    this.format = DateTimeStampFormat.clock,
    this.isLive = true,
    this.style = StoryWidgetTheme.dark,
  })  : timestampIso = timestampIso ?? DateTime.now().toIso8601String(),
        super(type: LayerType.dateTime);

  DateTime get resolvedTime =>
      isLive ? DateTime.now() : (DateTime.tryParse(timestampIso) ?? DateTime.now());

  static const _months = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];
  static const _weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

  static String formatTime(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)}';
  }

  static String formatMonth(DateTime dt) => _months[dt.month - 1];
  static String formatWeekday(DateTime dt) => _weekdays[dt.weekday - 1];
  static String formatDay(DateTime dt) => dt.day.toString().padLeft(2, '0');

  @override
  DateTimeLayer copyWith({
    String? id,
    TransformData? transform,
    String? timestampIso,
    DateTimeStampFormat? format,
    bool? isLive,
    StoryWidgetTheme? style,
  }) {
    return DateTimeLayer(
      id: id ?? this.id,
      transform: transform ?? this.transform,
      timestampIso: timestampIso ?? this.timestampIso,
      format: format ?? this.format,
      isLive: isLive ?? this.isLive,
      style: style ?? this.style,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'widget': 'datetime',
        'key': id,
        'timestampIso': timestampIso,
        'format': format.name,
        'isLive': isLive,
        'style': style.name,
        'position': transform.toList(),
      };

  factory DateTimeLayer.fromJson(Map<String, dynamic> json) {
    final fmtName = json['format']?.toString();
    final fmt = DateTimeStampFormat.values.firstWhere(
      (f) => f.name == fmtName,
      orElse: () => DateTimeStampFormat.clock,
    );
    final styleName = json['style']?.toString();
    final style = StoryWidgetTheme.values.firstWhere(
      (s) => s.name == styleName,
      orElse: () => StoryWidgetTheme.dark,
    );
    return DateTimeLayer(
      id: json['key']?.toString() ?? '',
      transform: json['position'] != null
          ? TransformData.fromList(json['position'])
          : TransformData(),
      timestampIso: json['timestampIso']?.toString(),
      format: fmt,
      isLive: json['isLive'] != false,
      style: style,
    );
  }
}
