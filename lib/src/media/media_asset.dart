import 'dart:io';
import 'dart:typed_data';
import 'package:story_editor/src/core/models/media_source.dart';

/// Media type classifications.
enum MediaAssetType {
  image,
  video,
  audio,
  gradient,
  solid,
}

/// Media source origins.
enum MediaAssetSource {
  camera,
  gallery,
  upload,
  addon,
  cloud,
  template,
}

/// Standard generic media asset representation across camera, gallery, canvas, and export.
class MediaAsset {
  final String id;
  final MediaAssetType type;
  final MediaAssetSource source;
  final String url;
  final Uint8List? bytes;
  final String? thumbnail;
  final double? width;
  final double? height;
  final Duration? duration;
  final List<int>? gradientColors;
  final int? solidColor;
  final Map<String, dynamic> metadata;

  const MediaAsset({
    required this.id,
    required this.type,
    required this.source,
    required this.url,
    this.bytes,
    this.thumbnail,
    this.width,
    this.height,
    this.duration,
    this.gradientColors,
    this.solidColor,
    this.metadata = const {},
  });

  /// Factory for creating an image asset from camera snapshot.
  factory MediaAsset.fromCameraPhoto({
    required String path,
    Uint8List? bytes,
    double? width,
    double? height,
  }) {
    return MediaAsset(
      id: 'cam_img_${DateTime.now().millisecondsSinceEpoch}',
      type: MediaAssetType.image,
      source: MediaAssetSource.camera,
      url: path,
      bytes: bytes,
      width: width ?? 1080,
      height: height ?? 1920,
    );
  }

  /// Factory for creating a video asset from camera recording.
  factory MediaAsset.fromCameraVideo({
    required String path,
    Duration? duration,
    String? thumbnail,
    double? width,
    double? height,
  }) {
    return MediaAsset(
      id: 'cam_vid_${DateTime.now().millisecondsSinceEpoch}',
      type: MediaAssetType.video,
      source: MediaAssetSource.camera,
      url: path,
      duration: duration ?? const Duration(seconds: 15),
      thumbnail: thumbnail,
      width: width ?? 1080,
      height: height ?? 1920,
    );
  }

  /// Convert to legacy MediaSource for backward compatibility.
  MediaSource toMediaSource() {
    final mediaType = type == MediaAssetType.video
        ? MediaType.video
        : MediaType.image;

    if (source == MediaAssetSource.camera ||
        source == MediaAssetSource.gallery ||
        source == MediaAssetSource.upload) {
      if (url.startsWith('assets/')) {
        return AssetMediaSource(url, type: mediaType);
      } else if (url.startsWith('http://') || url.startsWith('https://')) {
        return NetworkMediaSource(url, type: mediaType);
      } else {
        return FileMediaSource(File(url), type: mediaType);
      }
    } else {
      return AssetMediaSource(url, type: mediaType);
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'source': source.name,
      'url': url,
      'thumbnail': thumbnail,
      'width': width,
      'height': height,
      'durationMs': duration?.inMilliseconds,
      'gradientColors': gradientColors,
      'solidColor': solidColor,
      'metadata': metadata,
    };
  }

  factory MediaAsset.fromJson(Map<String, dynamic> json) {
    return MediaAsset(
      id: json['id'] as String? ?? 'asset_${DateTime.now().millisecondsSinceEpoch}',
      type: MediaAssetType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => MediaAssetType.image,
      ),
      source: MediaAssetSource.values.firstWhere(
        (s) => s.name == json['source'],
        orElse: () => MediaAssetSource.gallery,
      ),
      url: json['url'] as String? ?? '',
      thumbnail: json['thumbnail'] as String?,
      width: (json['width'] as num?)?.toDouble(),
      height: (json['height'] as num?)?.toDouble(),
      duration: json['durationMs'] != null
          ? Duration(milliseconds: json['durationMs'] as int)
          : null,
      gradientColors: (json['gradientColors'] as List<dynamic>?)
          ?.map((e) => e as int)
          .toList(),
      solidColor: json['solidColor'] as int?,
      metadata: json['metadata'] as Map<String, dynamic>? ?? {},
    );
  }

  MediaAsset copyWith({
    String? id,
    MediaAssetType? type,
    MediaAssetSource? source,
    String? url,
    Uint8List? bytes,
    String? thumbnail,
    double? width,
    double? height,
    Duration? duration,
    List<int>? gradientColors,
    int? solidColor,
    Map<String, dynamic>? metadata,
  }) {
    return MediaAsset(
      id: id ?? this.id,
      type: type ?? this.type,
      source: source ?? this.source,
      url: url ?? this.url,
      bytes: bytes ?? this.bytes,
      thumbnail: thumbnail ?? this.thumbnail,
      width: width ?? this.width,
      height: height ?? this.height,
      duration: duration ?? this.duration,
      gradientColors: gradientColors ?? this.gradientColors,
      solidColor: solidColor ?? this.solidColor,
      metadata: metadata ?? this.metadata,
    );
  }
}
