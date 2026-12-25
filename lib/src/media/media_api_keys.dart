import 'dart:async';

import 'free_media_providers.dart';
import 'media_providers.dart';

/// Host-supplied API keys for third-party GIF, sticker, and music providers.
///
/// No API keys are ever bundled inside the SDK. Pass this via
/// `StoryEditorConfig(mediaApiKeys: ...)` or
/// `MediaProviderRegistry.instance.configureApiKeys(...)`.
class MediaApiKeys {
  /// Free API key for KLIPY (`https://api.klipy.com`).
  final String? klipyApiKey;

  /// Optional API key for GIPHY (`https://api.giphy.com`).
  final String? giphyApiKey;

  /// Optional custom KLIPY base URL override (e.g., for your own proxy server).
  final String klipyBaseUrl;

  /// Optional custom GIPHY base URL override (e.g., for your own proxy server).
  final String giphyBaseUrl;

  /// Optional custom key-value map for third-party provider plugins.
  final Map<String, String> customKeys;

  /// When `true` and no KLIPY key is supplied, registers the keyless
  /// [IconifyStickerProvider] automatically.
  final bool enableKeylessStickerFallback;

  const MediaApiKeys({
    this.klipyApiKey,
    this.giphyApiKey,
    this.klipyBaseUrl = 'https://api.klipy.com',
    this.giphyBaseUrl = 'https://api.giphy.com',
    this.customKeys = const {},
    this.enableKeylessStickerFallback = true,
  });

  /// Returns a custom key for any third-party provider plugin.
  String? keyFor(String providerId) => customKeys[providerId];

  bool get hasKlipy => klipyApiKey != null && klipyApiKey!.trim().isNotEmpty;
  bool get hasGiphy => giphyApiKey != null && giphyApiKey!.trim().isNotEmpty;
}

/// GIPHY GIF provider (`https://api.giphy.com`) configured via host-supplied API key.
class GiphyGifProvider implements GifProvider {
  final String apiKey;
  final String baseUrl;
  final JsonGetFetcher? fetcher;

  const GiphyGifProvider({
    required this.apiKey,
    this.baseUrl = 'https://api.giphy.com',
    this.fetcher,
  });

  @override
  String get id => 'giphy_gifs';

  @override
  String get displayName => 'GIPHY GIFs';

  @override
  Future<MediaPage<RemoteGif>> trending({int limit = 24, String? cursor}) async {
    final offset = int.tryParse(cursor ?? '') ?? 0;
    final uri = Uri.parse('$baseUrl/v1/gifs/trending').replace(
      queryParameters: {
        'api_key': apiKey,
        'limit': '${limit.clamp(1, 50)}',
        'offset': '$offset',
        'rating': 'g',
      },
    );
    return _fetch(uri, offset, limit);
  }

  @override
  Future<MediaPage<RemoteGif>> search(
    String query, {
    int limit = 24,
    String? cursor,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return trending(limit: limit, cursor: cursor);
    final offset = int.tryParse(cursor ?? '') ?? 0;
    final uri = Uri.parse('$baseUrl/v1/gifs/search').replace(
      queryParameters: {
        'api_key': apiKey,
        'q': trimmed,
        'limit': '${limit.clamp(1, 50)}',
        'offset': '$offset',
        'rating': 'g',
      },
    );
    return _fetch(uri, offset, limit);
  }

  Future<MediaPage<RemoteGif>> _fetch(Uri uri, int offset, int limit) async {
    final json = fetcher != null
        ? await fetcher!(uri)
        : await defaultMediaJsonGet(uri);
    return parseResponse(json, offset: offset, limit: limit);
  }

  /// Parses a GIPHY v1 JSON response into a paginated [MediaPage].
  static MediaPage<RemoteGif> parseResponse(
    Map<String, dynamic> json, {
    int offset = 0,
    int limit = 24,
  }) {
    final items = json['data'];
    if (items is! List) return const MediaPage(data: []);

    final out = <RemoteGif>[];
    for (final raw in items) {
      if (raw is! Map<String, dynamic>) continue;
      final images = raw['images'];
      if (images is! Map<String, dynamic>) continue;
      final original = images['original'] as Map<String, dynamic>?;
      final preview =
          (images['fixed_width_small'] ?? images['fixed_width'] ?? original)
              as Map<String, dynamic>?;
      final mediaUrl = original?['url']?.toString() ?? '';
      final previewUrl = preview?['url']?.toString() ?? mediaUrl;
      if (mediaUrl.isEmpty) continue;
      out.add(
        RemoteGif(
          id: raw['id']?.toString() ?? mediaUrl,
          title: raw['title']?.toString() ?? '',
          previewUrl: previewUrl,
          mediaUrl: mediaUrl,
          width: int.tryParse(original?['width']?.toString() ?? '') ?? 200,
          height: int.tryParse(original?['height']?.toString() ?? '') ?? 200,
          attribution: 'Powered by GIPHY',
        ),
      );
    }

    final pagination = json['pagination'] as Map<String, dynamic>?;
    final total = (pagination?['total_count'] as num?)?.toInt();
    final nextOffset = offset + out.length;
    final hasNext =
        total != null ? nextOffset < total : out.length >= limit;
    return MediaPage(
      data: out,
      nextCursor: hasNext ? '$nextOffset' : null,
      hasNext: hasNext,
    );
  }
}
