import 'package:flutter/material.dart';
import '../../core/models/editor_layer.dart';
import '../../core/models/transform_data.dart';

class TextLayer extends EditorLayer {
  final String text;
  final String fontFamily;
  final Color color;
  final double fontSize;
  final TextAlign textAlign;
  final bool hasBackground;

  TextLayer({
    required super.id,
    super.transform,
    required this.text,
    this.fontFamily = 'Inter',
    Color? color,
    this.fontSize = 30.0,
    this.textAlign = TextAlign.center,
    this.hasBackground = false,
  }) : color = color ?? const Color(0xFFFFFFFF),
       super(type: LayerType.text);

  @override
  TextLayer copyWith({
    String? id,
    TransformData? transform,
    String? text,
    String? fontFamily,
    Color? color,
    double? fontSize,
    TextAlign? textAlign,
    bool? hasBackground,
  }) {
    return TextLayer(
      id: id ?? this.id,
      transform: transform ?? this.transform,
      text: text ?? this.text,
      fontFamily: fontFamily ?? this.fontFamily,
      color: color ?? this.color,
      fontSize: fontSize ?? this.fontSize,
      textAlign: textAlign ?? this.textAlign,
      hasBackground: hasBackground ?? this.hasBackground,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'widget': 'text',
      'key': id,
      'font': fontFamily,
      'color': color.toARGB32(),
      'data': text,
      'fontSize': fontSize,
      'textAlign': textAlign.name,
      'hasBackground': hasBackground,
      'position': transform.toList(),
    };
  }

  factory TextLayer.fromJson(Map<String, dynamic> json) {
    final alignName = json['textAlign']?.toString();
    final align = TextAlign.values.firstWhere(
      (a) => a.name == alignName,
      orElse: () => TextAlign.center,
    );
    return TextLayer(
      id: json['key']?.toString() ?? '',
      transform: json['position'] != null
          ? TransformData.fromList(json['position'])
          : TransformData(),
      text: json['data']?.toString() ?? '',
      fontFamily: json['font']?.toString() ?? 'Inter',
      color: json['color'] != null ? Color(json['color'] as int) : null,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 30.0,
      textAlign: align,
      hasBackground: json['hasBackground'] as bool? ?? false,
    );
  }
}
