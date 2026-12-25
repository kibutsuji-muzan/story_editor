import 'dart:async';
import 'media_asset.dart';

/// Abstract service for accessing device media gallery or curated asset library.
abstract class GalleryService {
  Future<List<MediaAsset>> getRecentMedia({int limit = 50});
  Future<MediaAsset?> pickMedia();
}

/// Default gallery service providing sample media items + device pickers.
class DefaultGalleryService implements GalleryService {
  static final DefaultGalleryService instance = DefaultGalleryService();

  final List<MediaAsset> _sampleGallery = [
    const MediaAsset(
      id: 'sample_gradient_1',
      type: MediaAssetType.gradient,
      source: MediaAssetSource.gallery,
      url: 'gradient://sunset',
      gradientColors: [0xFFFF5E3A, 0xFFFF2A68],
      thumbnail: 'assets/img.jpg',
      width: 1080,
      height: 1920,
    ),
    const MediaAsset(
      id: 'sample_gradient_2',
      type: MediaAssetType.gradient,
      source: MediaAssetSource.gallery,
      url: 'gradient://cyberpunk',
      gradientColors: [0xFF00F2FE, 0xFF4FACFE],
      width: 1080,
      height: 1920,
    ),
    const MediaAsset(
      id: 'sample_gradient_3',
      type: MediaAssetType.gradient,
      source: MediaAssetSource.gallery,
      url: 'gradient://neon_purple',
      gradientColors: [0xFF654EA3, 0xFFEAAFC8],
      width: 1080,
      height: 1920,
    ),
    const MediaAsset(
      id: 'sample_gradient_4',
      type: MediaAssetType.gradient,
      source: MediaAssetSource.gallery,
      url: 'gradient://emerald',
      gradientColors: [0xFF11998E, 0xFF38EF7D],
      width: 1080,
      height: 1920,
    ),
    const MediaAsset(
      id: 'sample_gradient_5',
      type: MediaAssetType.gradient,
      source: MediaAssetSource.gallery,
      url: 'gradient://midnight',
      gradientColors: [0xFF0F2027, 0xFF203A43, 0xFF2C5364],
      width: 1080,
      height: 1920,
    ),
    const MediaAsset(
      id: 'sample_photo_1',
      type: MediaAssetType.image,
      source: MediaAssetSource.gallery,
      url: 'assets/img.jpg',
      thumbnail: 'assets/img.jpg',
      width: 1080,
      height: 1920,
    ),
  ];

  @override
  Future<List<MediaAsset>> getRecentMedia({int limit = 50}) async {
    return _sampleGallery.take(limit).toList();
  }

  @override
  Future<MediaAsset?> pickMedia() async {
    // In standard mock/app context, return the first sample or user-selected asset
    if (_sampleGallery.isNotEmpty) {
      return _sampleGallery.first;
    }
    return null;
  }

  void addSampleAsset(MediaAsset asset) {
    _sampleGallery.insert(0, asset);
  }
}
