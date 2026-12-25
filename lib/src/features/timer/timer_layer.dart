import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';
import '../../widgets/story_sticker_surface.dart';

class TimerLayer extends EditorLayer {
  final String duration;
  final int durationSeconds;
  final String createdAt;
  final String endsAt;
  final String label;
  final StoryWidgetTheme style;

  TimerLayer({
    required super.id,
    super.transform,
    String? duration,
    int? durationSeconds,
    String? createdAt,
    String? endsAt,
    this.label = '',
    this.style = StoryWidgetTheme.dark,
  })  : durationSeconds = _resolveSeconds(durationSeconds, duration),
        duration = formatDuration(
          Duration(seconds: _resolveSeconds(durationSeconds, duration)),
        ),
        createdAt = createdAt ?? DateTime.now().toUtc().toIso8601String(),
        endsAt = endsAt ??
            (DateTime.tryParse(createdAt ?? '')?.toUtc() ?? DateTime.now().toUtc())
                .add(Duration(seconds: _resolveSeconds(durationSeconds, duration)))
                .toIso8601String(),
        super(type: LayerType.timer);

  /// Parses `DD:HH:MM:SS`, `HH:MM:SS`, `MM:SS`, or bare positive seconds (`"90"`).
  /// Invalid or negative values safely return [Duration.zero].
  static Duration parseDuration(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.startsWith('-')) return Duration.zero;

    if (!trimmed.contains(':')) {
      final secs = int.tryParse(trimmed);
      if (secs == null || secs <= 0) return Duration.zero;
      return Duration(seconds: secs);
    }

    final parts = trimmed.split(':').map((p) => int.tryParse(p.trim())).toList();
    if (parts.any((p) => p == null || p < 0)) return Duration.zero;

    return switch (parts.length) {
      2 => Duration(minutes: parts[0]!, seconds: parts[1]!),
      3 => Duration(hours: parts[0]!, minutes: parts[1]!, seconds: parts[2]!),
      4 => Duration(
          days: parts[0]!,
          hours: parts[1]!,
          minutes: parts[2]!,
          seconds: parts[3]!,
        ),
      _ => Duration.zero,
    };
  }

  /// Formats a duration as `HH:MM:SS` (or `MM:SS` when [compact] and `< 1 hour`).
  static String formatDuration(Duration d, {bool compact = false}) {
    final safe = d.isNegative ? Duration.zero : d;
    String two(int n) => n.toString().padLeft(2, '0');
    final hours = safe.inHours;
    final minutes = safe.inMinutes.remainder(60);
    final seconds = safe.inSeconds.remainder(60);
    if (compact && hours == 0) {
      return '${two(minutes)}:${two(seconds)}';
    }
    return '${two(hours)}:${two(minutes)}:${two(seconds)}';
  }

  static int _resolveSeconds(int? explicit, String? legacy) {
    if (explicit != null && explicit > 0) return explicit;
    if (legacy != null) return parseDuration(legacy).inSeconds;
    return 0;
  }

  /// Accurate ceiling remaining duration so `10s` shows `10 → 9 → ... → 1 → 0`.
  Duration remainingAt([DateTime? now]) {
    final target = DateTime.tryParse(endsAt)?.toUtc();
    if (target == null) return Duration.zero;
    final current = (now ?? DateTime.now()).toUtc();
    final diffMs = target.difference(current).inMilliseconds;
    if (diffMs <= 0) return Duration.zero;
    return Duration(seconds: (diffMs / 1000).ceil());
  }

  /// Elapsed fraction in `[0.0, 1.0]`.
  double progressAt([DateTime? now]) {
    if (durationSeconds <= 0) return 1.0;
    final target = DateTime.tryParse(endsAt)?.toUtc();
    if (target == null) return 1.0;
    final current = (now ?? DateTime.now()).toUtc();
    final remainingMs = target.difference(current).inMilliseconds;
    final totalMs = durationSeconds * 1000;
    return (1.0 - (remainingMs / totalMs)).clamp(0.0, 1.0);
  }

  @override
  TimerLayer copyWith({
    String? id,
    TransformData? transform,
    String? duration,
    int? durationSeconds,
    String? createdAt,
    String? endsAt,
    String? label,
    StoryWidgetTheme? style,
  }) {
    return TimerLayer(
      id: id ?? this.id,
      transform: transform ?? this.transform,
      duration: duration ?? this.duration,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      createdAt: createdAt ?? this.createdAt,
      endsAt: endsAt ?? this.endsAt,
      label: label ?? this.label,
      style: style ?? this.style,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'widget': 'timer',
      'key': id,
      'duration': duration,
      'durationSeconds': durationSeconds,
      'createdAt': createdAt,
      'endsAt': endsAt,
      if (label.isNotEmpty) 'label': label,
      'style': style.name,
      'position': transform.toList(),
    };
  }

  factory TimerLayer.fromJson(Map<String, dynamic> json) {
    final styleName = json['style']?.toString();
    final style = StoryWidgetTheme.values.firstWhere(
      (s) => s.name == styleName,
      orElse: () => StoryWidgetTheme.dark,
    );
    return TimerLayer(
      id: json['key']?.toString() ?? '',
      transform: json['position'] != null
          ? TransformData.fromList(json['position'])
          : TransformData(),
      duration: json['duration']?.toString(),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      createdAt: json['createdAt']?.toString(),
      endsAt: json['endsAt']?.toString(),
      label: json['label']?.toString() ?? '',
      style: style,
    );
  }
}
