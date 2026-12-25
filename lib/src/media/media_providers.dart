import 'dart:async';
import '../features/music/music_manager.dart';
import '../features/sticker/sticker_registry.dart';
import 'free_media_providers.dart';
import 'media_api_keys.dart';

/// Standard paginated result envelope following clean REST/API-design conventions.
class MediaPage<T> {
  final List<T> data;
  final String? nextCursor;
  final bool hasNext;

  const MediaPage({
    required this.data,
    this.nextCursor,
    this.hasNext = false,
  });
}

/// Pluggable GIF item returned by any third-party provider (KLIPY, GIPHY, custom).
class RemoteGif {
  final String id;
  final String title;
  final String previewUrl;
  final String mediaUrl;
  final int width;
  final int height;
  final String attribution;

  const RemoteGif({
    required this.id,
    required this.title,
    required this.previewUrl,
    required this.mediaUrl,
    this.width = 200,
    this.height = 200,
    this.attribution = '',
  });
}

/// Abstract pluggable GIF provider (no API keys are ever shipped in core SDK).
abstract interface class GifProvider {
  String get id;
  String get displayName;
  Future<MediaPage<RemoteGif>> trending({int limit = 24, String? cursor});
  Future<MediaPage<RemoteGif>> search(String query, {int limit = 24, String? cursor});
}

/// Abstract pluggable sticker pack/search provider (OpenMoji, Twemoji, KLIPY, GIPHY, local).
abstract interface class StickerProvider {
  String get id;
  String get displayName;
  Future<MediaPage<StickerDefinition>> search(String query, {int limit = 30, String? cursor});
  Future<MediaPage<StickerDefinition>> byCategory(String category, {int limit = 30, String? cursor});
}

/// Abstract pluggable music/song search provider (Audius, iTunes previews, Jamendo, custom).
abstract interface class MusicProvider {
  String get id;
  String get displayName;
  Future<MediaPage<MusicTrack>> trending({int limit = 20, String? cursor});
  Future<MediaPage<MusicTrack>> search(String query, {int limit = 20, String? cursor});
}

/// Zero-dependency in-memory registry for host-registered media providers.
///
/// Keyless CDN sticker/music defaults can be registered via [MediaProviderRegistry]
/// or overridden completely by the integrating app with its own API keys.
class MediaProviderRegistry {
  static final MediaProviderRegistry instance = MediaProviderRegistry();

  final Map<String, GifProvider> _gifProviders = {};
  final Map<String, StickerProvider> _stickerProviders = {};
  final Map<String, MusicProvider> _musicProviders = {};

  List<GifProvider> get gifProviders => List.unmodifiable(_gifProviders.values);
  List<StickerProvider> get stickerProviders => List.unmodifiable(_stickerProviders.values);
  List<MusicProvider> get musicProviders => List.unmodifiable(_musicProviders.values);

  void registerGifProvider(GifProvider provider) => _gifProviders[provider.id] = provider;
  void registerStickerProvider(StickerProvider provider) => _stickerProviders[provider.id] = provider;
  void registerMusicProvider(MusicProvider provider) => _musicProviders[provider.id] = provider;

  void unregisterGifProvider(String id) => _gifProviders.remove(id);
  void unregisterStickerProvider(String id) => _stickerProviders.remove(id);
  void unregisterMusicProvider(String id) => _musicProviders.remove(id);

  /// Configures GIF/sticker providers from host-supplied [MediaApiKeys].
  ///
  /// Registering KLIPY configures both [KlipyGifProvider] and
  /// [KlipyStickerProvider]. Registering GIPHY configures [GiphyGifProvider].
  void configureApiKeys(MediaApiKeys keys) {
    if (keys.hasKlipy) {
      final key = keys.klipyApiKey!.trim();
      registerGifProvider(
        KlipyGifProvider(apiKey: key, baseUrl: keys.klipyBaseUrl),
      );
      registerStickerProvider(
        KlipyStickerProvider(apiKey: key, baseUrl: keys.klipyBaseUrl),
      );
    } else if (keys.enableKeylessStickerFallback &&
        !_stickerProviders.containsKey('iconify_stickers')) {
      registerStickerProvider(const IconifyStickerProvider());
    }
    if (keys.hasGiphy) {
      registerGifProvider(
        GiphyGifProvider(
          apiKey: keys.giphyApiKey!.trim(),
          baseUrl: keys.giphyBaseUrl,
        ),
      );
    }
  }
}

/// Lightweight keyless local fallback backed by the O(1)-indexed [StickerRegistry].
class LocalStickerProvider implements StickerProvider {
  const LocalStickerProvider();

  @override
  String get id => 'local_stickers';

  @override
  String get displayName => 'Built-in Stickers';

  @override
  Future<MediaPage<StickerDefinition>> byCategory(
    String category, {
    int limit = 30,
    String? cursor,
  }) async {
    final items = StickerRegistry.instance.getByCategory(category).take(limit).toList();
    return MediaPage(data: items);
  }

  @override
  Future<MediaPage<StickerDefinition>> search(
    String query, {
    int limit = 30,
    String? cursor,
  }) async {
    final items = StickerRegistry.instance.search(query).take(limit).toList();
    return MediaPage(data: items);
  }
}

/// Lightweight keyless local fallback backed by [MusicManager].
class LocalMusicProvider implements MusicProvider {
  const LocalMusicProvider();

  @override
  String get id => 'local_music';

  @override
  String get displayName => 'Sample Library';

  @override
  Future<MediaPage<MusicTrack>> trending({int limit = 20, String? cursor}) async {
    return MediaPage(data: MusicManager.instance.tracks.take(limit).toList());
  }

  @override
  Future<MediaPage<MusicTrack>> search(
    String query, {
    int limit = 20,
    String? cursor,
  }) async {
    final lower = query.toLowerCase();
    final filtered = MusicManager.instance.tracks
        .where(
          (t) =>
              t.title.toLowerCase().contains(lower) ||
              t.artist.toLowerCase().contains(lower),
        )
        .take(limit)
        .toList();
    return MediaPage(data: filtered);
  }
}
