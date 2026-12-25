import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';
import '../../widgets/story_sticker_surface.dart';

class LinkLayer extends EditorLayer {
  final String url;
  final String label;
  final StoryWidgetTheme style;

  LinkLayer({
    required super.id,
    super.transform,
    required this.url,
    this.label = '',
    this.style = StoryWidgetTheme.light,
  }) : super(type: LayerType.link);

  /// Normalizes user input to a valid `http`/`https` URL, or returns `null` if unsafe/invalid.
  static String? normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final withScheme = trimmed.contains('://') ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(withScheme);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty || !uri.host.contains('.')) {
      return null;
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
    return uri.toString();
  }

  /// Display text shown inside the pill (custom label, else clean domain).
  String get displayLabel {
    if (label.trim().isNotEmpty) return label.trim();
    final host = Uri.tryParse(url)?.host ?? url;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  @override
  LinkLayer copyWith({
    String? id,
    TransformData? transform,
    String? url,
    String? label,
    StoryWidgetTheme? style,
  }) {
    return LinkLayer(
      id: id ?? this.id,
      transform: transform ?? this.transform,
      url: url ?? this.url,
      label: label ?? this.label,
      style: style ?? this.style,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'widget': 'link',
        'key': id,
        'url': url,
        if (label.isNotEmpty) 'label': label,
        'style': style.name,
        'position': transform.toList(),
      };

  factory LinkLayer.fromJson(Map<String, dynamic> json) {
    final styleName = json['style']?.toString();
    final style = StoryWidgetTheme.values.firstWhere(
      (s) => s.name == styleName,
      orElse: () => StoryWidgetTheme.light,
    );
    return LinkLayer(
      id: json['key']?.toString() ?? '',
      transform: json['position'] != null
          ? TransformData.fromList(json['position'])
          : TransformData(),
      url: json['url']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      style: style,
    );
  }
}
