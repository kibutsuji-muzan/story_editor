import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:story_editor/story_editor.dart';

/// Real device gallery picker backed by `image_picker` (kept in `example/`).
class ImagePickerGalleryService implements GalleryService {
  final ImagePicker _picker = ImagePicker();

  static const _imageExtensions = {'.jpg', '.jpeg', '.png', '.webp', '.heic'};

  @override
  Future<List<MediaAsset>> getRecentMedia({int limit = 50}) async {
    try {
      final granted = await PlatformPermissionService.instance
          .hasPermission(StoryPermission.photos);
      if (granted && Platform.isAndroid) {
        final dirs = [
          Directory('/storage/emulated/0/DCIM/Camera'),
          Directory('/storage/emulated/0/DCIM'),
          Directory('/storage/emulated/0/Pictures'),
          Directory('/storage/emulated/0/Download'),
        ];
        final files = <File>[];
        final seen = <String>{};
        for (final dir in dirs) {
          if (!dir.existsSync()) continue;
          try {
            for (final entity in dir.listSync(followLinks: false)) {
              if (entity is! File) continue;
              final lower = entity.path.toLowerCase();
              final dot = lower.lastIndexOf('.');
              if (dot == -1 || !_imageExtensions.contains(lower.substring(dot))) {
                continue;
              }
              if (seen.add(entity.path)) files.add(entity);
            }
          } catch (_) {
            // Skip unreadable folder under scoped storage.
          }
        }
        if (files.isNotEmpty) {
          files.sort((a, b) {
            try {
              return b.lastModifiedSync().compareTo(a.lastModifiedSync());
            } catch (_) {
              return 0;
            }
          });
          return files
              .take(limit)
              .map(
                (f) => MediaAsset(
                  id: 'device_${f.path.hashCode}',
                  type: MediaAssetType.image,
                  source: MediaAssetSource.gallery,
                  url: f.path,
                  thumbnail: f.path,
                ),
              )
              .toList();
        }
      }
    } catch (_) {
      // Fall back to sample gallery items below.
    }
    return DefaultGalleryService.instance.getRecentMedia(limit: limit);
  }

  @override
  Future<MediaAsset?> pickMedia() async {
    final file = await _picker.pickMedia();
    if (file == null) return null;
    final lower = file.path.toLowerCase();
    final isVideo = (file.mimeType?.startsWith('video/') ?? false) ||
        lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.webm');
    return MediaAsset(
      id: 'gallery_${DateTime.now().millisecondsSinceEpoch}',
      type: isVideo ? MediaAssetType.video : MediaAssetType.image,
      source: MediaAssetSource.gallery,
      url: file.path,
      thumbnail: isVideo ? null : file.path,
    );
  }
}
