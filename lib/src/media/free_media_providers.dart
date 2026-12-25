import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../features/music/music_manager.dart';
import '../features/sticker/sticker_registry.dart';
import 'media_providers.dart';

/// Optional injectable HTTP JSON GET function for unit tests or custom clients (e.g. Web/Dio).
typedef JsonGetFetcher = Future<Map<String, dynamic>> Function(
  Uri uri, {
  Map<String, String> headers,
});

/// Default `dart:io` JSON GET helper with bounded timeout and guaranteed cleanup.
Future<Map<String, dynamic>> defaultMediaJsonGet(
  Uri uri, {
  Map<String, String> headers = const {},
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final request = await client.getUrl(uri).timeout(const Duration(seconds: 10));
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    headers.forEach(request.headers.set);
    final response = await request.close().timeout(const Duration(seconds: 10));
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'HTTP ${response.statusCode} fetching $uri',
        uri: uri,
      );
    }
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected a JSON object response.');
  } finally {
    client.close(force: false);
  }
}

/// KLIPY GIF provider (`https://api.klipy.com`).
///
/// Requires a host-app-supplied free API key (never bundled in the SDK).
/// Attribution requirement: display `"Search KLIPY"` in the search input placeholder.
class KlipyGifProvider implements GifProvider {
  final String apiKey;
  final String baseUrl;
  final JsonGetFetcher fetcher;

  const KlipyGifProvider({
    required this.apiKey,
    this.baseUrl = 'https://api.klipy.com',
    this.fetcher = defaultMediaJsonGet,
  });

  @override
  String get id => 'klipy_gifs';

  @override
  String get displayName => 'KLIPY GIFs';

  @override
  Future<MediaPage<RemoteGif>> trending({int limit = 24, String? cursor}) async {
    final page = int.tryParse(cursor ?? '') ?? 1;
    final uri = Uri.parse('$baseUrl/api/v1/$apiKey/gifs/trending').replace(
      queryParameters: {
        'page': '$page',
        'per_page': '${limit.clamp(1, 50)}',
      },
    );
    return _fetchPage(uri, page);
  }

  @override
  Future<MediaPage<RemoteGif>> search(
    String query, {
    int limit = 24,
    String? cursor,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return trending(limit: limit, cursor: cursor);
    final page = int.tryParse(cursor ?? '') ?? 1;
    final uri = Uri.parse('$baseUrl/api/v1/$apiKey/gifs/search').replace(
      queryParameters: {
        'q': trimmed,
        'page': '$page',
        'per_page': '${limit.clamp(1, 50)}',
      },
    );
    return _fetchPage(uri, page);
  }

  Future<MediaPage<RemoteGif>> _fetchPage(Uri uri, int currentPage) async {
    final json = await fetcher(uri);
    return parseResponse(json, currentPage: currentPage);
  }

  /// Parses a KLIPY v1 JSON envelope into a paginated [MediaPage].
  static MediaPage<RemoteGif> parseResponse(
    Map<String, dynamic> json, {
    int currentPage = 1,
  }) {
    final outer = json['data'];
    if (outer is! Map<String, dynamic>) {
      return const MediaPage(data: []);
    }
    final rawItems = outer['data'];
    if (rawItems is! List) {
      return const MediaPage(data: []);
    }

    final gifs = <RemoteGif>[];
    for (final raw in rawItems) {
      if (raw is! Map<String, dynamic>) continue;

      final Map<String, dynamic>? full;
      final Map<String, dynamic>? preview;
      final fileMap = raw['file'];
      final formats = raw['media_formats'];
      if (fileMap is Map<String, dynamic>) {
        // Live KLIPY v1 schema: file.{hd,md,sm,xs}.{webp,gif,jpg,png}.{url,width,height}
        full = _pickKlipyFile(fileMap, const ['md', 'hd', 'sm', 'xs'], const ['webp', 'gif']);
        preview = _pickKlipyFile(fileMap, const ['sm', 'xs', 'md', 'hd'], const ['webp', 'gif']);
      } else if (formats is Map<String, dynamic>) {
        // Fallback for Tenor-shaped mocks/proxies.
        full = _pickFormat(formats, const ['gif', 'mediumgif', 'mp4', 'tinygif']);
        preview = _pickFormat(formats, const ['tinygif', 'nanogif', 'mediumgif', 'gif']);
      } else {
        continue;
      }

      final mediaUrl = full?['url']?.toString() ?? '';
      final previewUrl = preview?['url']?.toString() ?? mediaUrl;
      if (mediaUrl.isEmpty) continue;

      final dims = full?['dims'];
      final width = dims is List && dims.isNotEmpty
          ? (dims[0] as num).toInt()
          : ((full?['width'] as num?)?.toInt() ?? 200);
      final height = dims is List && dims.length > 1
          ? (dims[1] as num).toInt()
          : ((full?['height'] as num?)?.toInt() ?? 200);

      gifs.add(
        RemoteGif(
          id: raw['id']?.toString() ?? '',
          title: raw['title']?.toString() ?? '',
          previewUrl: previewUrl,
          mediaUrl: mediaUrl,
          width: width,
          height: height,
          attribution: 'Search KLIPY',
        ),
      );
    }

    final hasNext = outer['has_next'] == true;
    final nextCursor = hasNext ? '${currentPage + 1}' : null;
    return MediaPage(data: gifs, nextCursor: nextCursor, hasNext: hasNext);
  }

  static Map<String, dynamic>? _pickKlipyFile(
    Map<String, dynamic> fileMap,
    List<String> tiers,
    List<String> exts,
  ) {
    for (final tier in tiers) {
      final variants = fileMap[tier];
      if (variants is! Map<String, dynamic>) continue;
      final picked = _pickFormat(variants, exts);
      if (picked != null) return picked;
    }
    return null;
  }

  static Map<String, dynamic>? _pickFormat(
    Map<String, dynamic> formats,
    List<String> preference,
  ) {
    for (final key in preference) {
      final candidate = formats[key];
      if (candidate is Map<String, dynamic> && (candidate['url']?.toString().isNotEmpty ?? false)) {
        return candidate;
      }
    }
    return null;
  }
}

/// KLIPY animated transparent Sticker provider (`https://api.klipy.com`).
///
/// Requires a host-app-supplied free API key (never bundled in the SDK).
class KlipyStickerProvider implements StickerProvider {
  final String apiKey;
  final String baseUrl;
  final JsonGetFetcher fetcher;

  const KlipyStickerProvider({
    required this.apiKey,
    this.baseUrl = 'https://api.klipy.com',
    this.fetcher = defaultMediaJsonGet,
  });

  @override
  String get id => 'klipy_stickers';

  @override
  String get displayName => 'KLIPY Stickers';

  @override
  Future<MediaPage<StickerDefinition>> byCategory(
    String category, {
    int limit = 30,
    String? cursor,
  }) {
    if (category == 'All') return search('', limit: limit, cursor: cursor);
    return search(category, limit: limit, cursor: cursor);
  }

  @override
  Future<MediaPage<StickerDefinition>> search(
    String query, {
    int limit = 30,
    String? cursor,
  }) async {
    final page = int.tryParse(cursor ?? '') ?? 1;
    final trimmed = query.trim();
    final endpoint = trimmed.isEmpty ? 'trending' : 'search';
    final uri = Uri.parse('$baseUrl/api/v1/$apiKey/stickers/$endpoint').replace(
      queryParameters: {
        if (trimmed.isNotEmpty) 'q': trimmed,
        'page': '$page',
        'per_page': '${limit.clamp(1, 50)}',
      },
    );
    final json = await fetcher(uri);
    final parsed = KlipyGifProvider.parseResponse(json, currentPage: page);
    return MediaPage(
      data: [
        for (final gif in parsed.data)
          StickerDefinition(
            id: 'klipy_${gif.id}',
            name: gif.title.isEmpty ? 'Sticker' : gif.title,
            category: trimmed.isEmpty ? 'Trending' : trimmed,
            content: gif.mediaUrl,
          ),
      ],
      nextCursor: parsed.nextCursor,
      hasNext: parsed.hasNext,
    );
  }
}

/// Keyless public Iconify SVG Sticker provider (`https://api.iconify.design`).
///
/// Defaults to Microsoft's MIT-licensed `fluent-emoji` collection. Supports any
/// Iconify prefix (e.g., `openmoji`, `twemoji`, `lucide`).
class IconifyStickerProvider implements StickerProvider {
  final String prefix;
  final String baseUrl;
  final JsonGetFetcher fetcher;

  const IconifyStickerProvider({
    this.prefix = 'fluent-emoji',
    this.baseUrl = 'https://api.iconify.design',
    this.fetcher = defaultMediaJsonGet,
  });

  @override
  String get id => 'iconify_$prefix';

  @override
  String get displayName => 'Iconify ($prefix)';

  @override
  Future<MediaPage<StickerDefinition>> byCategory(
    String category, {
    int limit = 30,
    String? cursor,
  }) =>
      search(category == 'All' ? 'smile' : category, limit: limit, cursor: cursor);

  @override
  Future<MediaPage<StickerDefinition>> search(
    String query, {
    int limit = 30,
    String? cursor,
  }) async {
    final trimmed = query.trim().isEmpty ? 'smile' : query.trim();
    final start = int.tryParse(cursor ?? '') ?? 0;
    final uri = Uri.parse('$baseUrl/search').replace(
      queryParameters: {
        'query': trimmed,
        'prefix': prefix,
        'limit': '${limit.clamp(1, 99)}',
        if (start > 0) 'start': '$start',
      },
    );
    final json = await fetcher(uri);
    return parseResponse(
      json,
      baseUrl: baseUrl,
      category: trimmed,
      start: start,
      limit: limit,
    );
  }

  /// Parses an Iconify `/search` JSON payload into SVG sticker URLs.
  static MediaPage<StickerDefinition> parseResponse(
    Map<String, dynamic> json, {
    String baseUrl = 'https://api.iconify.design',
    String category = 'Emoji',
    int start = 0,
    int limit = 30,
  }) {
    final rawIcons = json['icons'];
    if (rawIcons is! List) return const MediaPage(data: []);
    final stickers = <StickerDefinition>[];
    for (final item in rawIcons) {
      final token = item.toString();
      final sep = token.indexOf(':');
      if (sep <= 0 || sep >= token.length - 1) continue;
      final iconPrefix = token.substring(0, sep);
      final iconName = token.substring(sep + 1);
      stickers.add(
        StickerDefinition(
          id: 'iconify_${iconPrefix}_$iconName',
          name: iconName.replaceAll('-', ' '),
          category: category,
          content: '$baseUrl/$iconPrefix/$iconName.svg',
        ),
      );
    }
    final total = (json['total'] as num?)?.toInt() ?? (start + stickers.length);
    final nextStart = start + stickers.length;
    final hasNext = stickers.isNotEmpty && nextStart < total && stickers.length >= limit;
    return MediaPage(
      data: stickers,
      nextCursor: hasNext ? '$nextStart' : null,
      hasNext: hasNext,
    );
  }
}

/// Keyless-capable Audius Music API v1 provider (`https://api.audius.co/v1`).
///
/// Works out of the box without credentials for read-only search/trending/streaming,
/// and accepts an optional host-app `apiKey` (`X-API-Key`) for higher free limits.
class AudiusMusicProvider implements MusicProvider {
  final String? apiKey;
  final String appName;
  final String baseUrl;
  final JsonGetFetcher fetcher;

  const AudiusMusicProvider({
    this.apiKey,
    this.appName = 'story_editor_sdk',
    this.baseUrl = 'https://api.audius.co/v1',
    this.fetcher = defaultMediaJsonGet,
  });

  @override
  String get id => 'audius_music';

  @override
  String get displayName => 'Audius Music';

  Map<String, String> get _headers => {
        if (apiKey != null && apiKey!.isNotEmpty) 'X-API-Key': apiKey!,
      };

  @override
  Future<MediaPage<MusicTrack>> trending({int limit = 20, String? cursor}) async {
    final offset = int.tryParse(cursor ?? '') ?? 0;
    final uri = Uri.parse('$baseUrl/tracks/trending').replace(
      queryParameters: {
        'app_name': appName,
        'limit': '${limit.clamp(1, 50)}',
        if (offset > 0) 'offset': '$offset',
      },
    );
    final json = await fetcher(uri, headers: _headers);
    return parseResponse(json, baseUrl: baseUrl, appName: appName, offset: offset, limit: limit);
  }

  @override
  Future<MediaPage<MusicTrack>> search(
    String query, {
    int limit = 20,
    String? cursor,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return trending(limit: limit, cursor: cursor);
    final offset = int.tryParse(cursor ?? '') ?? 0;
    final uri = Uri.parse('$baseUrl/tracks/search').replace(
      queryParameters: {
        'query': trimmed,
        'app_name': appName,
        'limit': '${limit.clamp(1, 50)}',
        if (offset > 0) 'offset': '$offset',
      },
    );
    final json = await fetcher(uri, headers: _headers);
    return parseResponse(json, baseUrl: baseUrl, appName: appName, offset: offset, limit: limit);
  }

  /// Parses an Audius `/v1/tracks/*` JSON payload into [MusicTrack] items.
  static MediaPage<MusicTrack> parseResponse(
    Map<String, dynamic> json, {
    String baseUrl = 'https://api.audius.co/v1',
    String appName = 'story_editor_sdk',
    int offset = 0,
    int limit = 20,
  }) {
    final rawData = json['data'];
    if (rawData is! List) return const MediaPage(data: []);

    final tracks = <MusicTrack>[];
    for (final raw in rawData) {
      if (raw is! Map<String, dynamic>) continue;
      final trackId = raw['id']?.toString() ?? '';
      if (trackId.isEmpty) continue;

      final user = raw['user'];
      final artist = user is Map<String, dynamic>
          ? (user['name']?.toString() ?? user['handle']?.toString() ?? 'Unknown Artist')
          : 'Unknown Artist';
      final artwork = raw['artwork'];
      final albumArt = artwork is Map<String, dynamic>
          ? (artwork['480x480']?.toString() ?? artwork['150x150']?.toString() ?? '')
          : '';
      final durationSec = (raw['duration'] as num?)?.toInt() ?? 0;
      final rawStream = raw['stream_url']?.toString();
      final audioUrl = (rawStream != null && rawStream.isNotEmpty)
          ? rawStream
          : '$baseUrl/tracks/$trackId/stream?app_name=${Uri.encodeQueryComponent(appName)}';

      tracks.add(
        MusicTrack(
          id: trackId,
          title: raw['title']?.toString() ?? 'Untitled',
          artist: artist,
          albumArt: albumArt,
          audioUrl: audioUrl,
          duration: Duration(seconds: durationSec),
        ),
      );
    }

    final hasNext = tracks.length >= limit;
    return MediaPage(
      data: tracks,
      nextCursor: hasNext ? '${offset + tracks.length}' : null,
      hasNext: hasNext,
    );
  }
}
