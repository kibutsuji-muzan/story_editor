import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../storia_sdk.dart';
import '../../features/image/image_layer_widget.dart';

class ImagePlugin extends EditorPlugin {
  /// Optional host-supplied gallery service (e.g. backed by `image_picker`).
  static GalleryService? galleryService;

  /// Optional host-supplied callback returning whether the user has already
  /// granted photo/media library access. Permissions are owned by the host app.
  static Future<bool> Function()? hasMediaAccess;

  /// Curated fallback web images shown stacked when media access is denied or
  /// fewer than 2 device photos are available.
  static const List<String> fallbackWebPreviewUrls = [
    'https://picsum.photos/id/1015/200/260',
    'https://picsum.photos/id/1018/200/260',
    'https://picsum.photos/id/1025/200/260',
    'https://picsum.photos/id/1039/200/260',
    'https://picsum.photos/id/1043/200/260',
    'https://picsum.photos/id/1069/200/260',
  ];

  /// Resolves 2 image sources (device files when media access is granted,
  /// otherwise 2 distinct random web URLs).
  static Future<List<String>> resolvePreviewSources({
    math.Random? random,
  }) async {
    final sources = <String>[];
    bool granted = false;
    try {
      granted = await (hasMediaAccess?.call() ?? Future.value(false));
    } catch (_) {
      granted = false;
    }

    if (granted) {
      try {
        final gallery = galleryService ?? DefaultGalleryService.instance;
        final items = await gallery.getRecentMedia(limit: 12);
        for (final item in items) {
          if (item.type != MediaAssetType.image) continue;
          final candidate = (item.thumbnail?.isNotEmpty ?? false)
              ? item.thumbnail!
              : item.url;
          if (candidate.isEmpty ||
              candidate.startsWith('gradient://') ||
              candidate.startsWith('assets/')) {
            continue;
          }
          if (candidate.startsWith('http://') ||
              candidate.startsWith('https://') ||
              File(candidate).existsSync()) {
            if (!sources.contains(candidate)) {
              sources.add(candidate);
              if (sources.length == 2) return sources;
            }
          }
        }
      } catch (_) {
        // Fall through to random web images.
      }
    }

    final rng = random ?? math.Random();
    final pool = List<String>.of(fallbackWebPreviewUrls)..shuffle(rng);
    for (final url in pool) {
      if (!sources.contains(url)) {
        sources.add(url);
        if (sources.length == 2) break;
      }
    }
    return sources;
  }

  const ImagePlugin()
    : super(id: 'image', name: 'Image', icon: LucideIcons.image);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.image};

  @override
  Set<String> get supportedWidgetTypes => const {'image'};

  @override
  EditorLayer createLayer() => ImageLayer(id: '', path: '');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    return ImageLayerWidget(layer: layer as ImageLayer);
  }

  @override
  Widget buildPreview(BuildContext context) => const _PhotoStackPreview();

  @override
  Map<String, dynamic> toJson(EditorLayer layer) {
    return (layer as ImageLayer).toJson();
  }

  @override
  EditorLayer fromJson(Map<String, dynamic> json) {
    return ImageLayer.fromJson(json);
  }

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    final gallery = galleryService ?? DefaultGalleryService.instance;
    final picked = await gallery.pickMedia();
    if (picked == null || picked.type == MediaAssetType.gradient) return;
    controller.addLayer(
      ImageLayer(
        id: LayerUtils.generateUniqueId('image'),
        path: picked.url,
      ),
    );
  }
}

class _PhotoStackPreview extends StatefulWidget {
  const _PhotoStackPreview();

  @override
  State<_PhotoStackPreview> createState() => _PhotoStackPreviewState();
}

class _PhotoStackPreviewState extends State<_PhotoStackPreview> {
  late final Future<List<String>> _sourcesFuture =
      ImagePlugin.resolvePreviewSources();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 108,
      height: 76,
      child: FutureBuilder<List<String>>(
        future: _sourcesFuture,
        builder: (context, snapshot) {
          final sources = snapshot.data ?? const <String>[];
          final backSrc = sources.length > 1 ? sources[1] : null;
          final frontSrc = sources.isNotEmpty ? sources[0] : null;

          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: const Offset(-20, -2),
                child: Transform.rotate(
                  angle: -0.15,
                  child: _StackedPhotoSheet(source: backSrc, tintIndex: 0),
                ),
              ),
              Transform.translate(
                offset: const Offset(19, 3),
                child: Transform.rotate(
                  angle: 0.10,
                  child: _StackedPhotoSheet(source: frontSrc, tintIndex: 1),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StackedPhotoSheet extends StatelessWidget {
  final String? source;
  final int tintIndex;

  const _StackedPhotoSheet({required this.source, required this.tintIndex});

  Widget _placeholder() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tintIndex == 0
            ? const Color(0xFF2B2E36)
            : const Color(0xFF343844),
      ),
      child: Center(
        child: Icon(
          LucideIcons.image,
          size: 18,
          color: Colors.white.withValues(alpha: 0.45),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final src = source;
    Widget media;
    if (src == null || src.isEmpty) {
      media = _placeholder();
    } else if (src.startsWith('http://') || src.startsWith('https://')) {
      media = Image.network(
        src,
        fit: BoxFit.cover,
        cacheWidth: 240,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    } else {
      media = Image.file(
        File(src),
        fit: BoxFit.cover,
        cacheWidth: 240,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }

    return Container(
      width: 54,
      height: 66,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.34),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9.5),
        child: media,
      ),
    );
  }
}
