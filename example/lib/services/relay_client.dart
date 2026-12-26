import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:storia_sdk/storia_sdk.dart';

/// Tiny HTTP client bridging the example Owner and Viewer devices over USB
/// (`adb reverse tcp:8787 tcp:8787` -> `http://127.0.0.1:8787`).
class StoryRelayClient {
  final String baseUrl;

  const StoryRelayClient({this.baseUrl = 'http://127.0.0.1:8787'});

  Future<bool> publishStory({
    required String id,
    required String authorName,
    required List<EditorLayer> layers,
    String? filterId,
    String? effectId,
    List<int> gradientColors = const [0xFF141824, 0xFF0A84FF],
  }) async {
    final registry = PluginRegistry.builtIn();
    final body = {
      'id': id,
      'authorName': authorName,
      'filterId': filterId,
      'effectId': effectId,
      'gradientColors': gradientColors,
      'layers': layers.map((l) => registry.toJson(l)).toList(),
    };
    return _post('/story', body);
  }

  Future<StoryFeedItem?> fetchStory() async {
    final json = await _get('/story');
    if (json == null) return null;
    final registry = PluginRegistry.builtIn();
    final rawLayers = json['layers'];
    final layers = <EditorLayer>[];
    if (rawLayers is List) {
      for (final item in rawLayers) {
        if (item is Map) {
          final parsed = registry.fromJson(Map<String, dynamic>.from(item));
          if (parsed != null) layers.add(parsed);
        }
      }
    }
    final rawGrad = json['gradientColors'];
    final colors = rawGrad is List && rawGrad.length >= 2
        ? rawGrad.map((e) => ColorFromInt.parse(e)).toList()
        : const [ColorFromInt.fallbackA, ColorFromInt.fallbackB];

    return StoryFeedItem(
      id: json['id']?.toString() ?? 'live_story',
      authorName: json['authorName']?.toString() ?? 'Owner',
      subtitle: 'Live via USB relay',
      segments: [
        StorySegmentItem(
          id: 'seg_${json['id'] ?? '1'}',
          layers: layers,
          filterId: json['filterId']?.toString(),
          effectId: json['effectId']?.toString(),
          placeholderGradient: colors,
        ),
      ],
    );
  }

  Future<void> reportView({
    required String viewerId,
    required String name,
  }) async {
    await _post('/view', {'viewerId': viewerId, 'name': name});
  }

  Future<void> reportInteraction({
    required String viewerId,
    required String viewerName,
    required String layerId,
    required String widgetType,
    required Map<String, dynamic> payload,
  }) async {
    await _post('/event', {
      'viewerId': viewerId,
      'viewerName': viewerName,
      'layerId': layerId,
      'widgetType': widgetType,
      'payload': payload,
    });
  }

  Future<StoryOwnerInsights> fetchInsights() async {
    final json = await _get('/insights');
    if (json == null) return const StoryOwnerInsights();

    final viewers = <StoryViewerEntry>[];
    final rawViewers = json['viewers'];
    if (rawViewers is List) {
      for (final v in rawViewers) {
        if (v is! Map) continue;
        viewers.add(
          StoryViewerEntry(
            id: v['id']?.toString() ?? '',
            name: v['name']?.toString() ?? 'Viewer',
            subtitle: v['subtitle']?.toString() ?? 'Just now',
            reactionEmoji: v['reactionEmoji']?.toString(),
            hasReplied: v['hasReplied'] == true,
          ),
        );
      }
    }

    final responses = <StoryWidgetResponse>[];
    final rawResponses = json['widgetResponses'];
    if (rawResponses is List) {
      for (final r in rawResponses) {
        if (r is! Map) continue;
        final entries = <StoryResponseEntry>[];
        final rawEntries = r['entries'];
        if (rawEntries is List) {
          for (final e in rawEntries) {
            if (e is! Map) continue;
            entries.add(
              StoryResponseEntry(
                label: e['label']?.toString() ?? '',
                value: e['value']?.toString() ?? '',
                fraction: (e['fraction'] as num?)?.toDouble(),
              ),
            );
          }
        }
        responses.add(
          StoryWidgetResponse(
            layerId: r['layerId']?.toString() ?? '',
            widgetType: r['widgetType']?.toString() ?? '',
            title: r['title']?.toString() ?? 'Widget',
            summary: r['summary']?.toString() ?? '',
            entries: entries,
          ),
        );
      }
    }

    return StoryOwnerInsights(
      viewCount: (json['viewCount'] as num?)?.toInt() ?? viewers.length,
      reactionCount: (json['reactionCount'] as num?)?.toInt() ?? 0,
      replyCount: (json['replyCount'] as num?)?.toInt() ?? 0,
      viewers: viewers,
      widgetResponses: responses,
    );
  }

  Future<Map<String, dynamic>?> _get(String path) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final req = await client.getUrl(Uri.parse('$baseUrl$path'));
      final res = await req.close();
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _post(String path, Map<String, dynamic> data) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final req = await client.postUrl(Uri.parse('$baseUrl$path'));
      final bytes = utf8.encode(jsonEncode(data));
      req.headers.contentType = ContentType.json;
      req.contentLength = bytes.length;
      req.add(bytes);
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}

class ColorFromInt {
  static const fallbackA = Color(0xFF141824);
  static const fallbackB = Color(0xFF0A84FF);

  static Color parse(dynamic raw) {
    final value = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
    return value != null ? Color(value) : fallbackA;
  }
}
