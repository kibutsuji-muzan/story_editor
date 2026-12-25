import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/layer_utils.dart';
import '../features/sticker/sticker_layer.dart';
import '../features/sticker/sticker_registry.dart';
import 'media_providers.dart';

enum RecentMediaKind { emoji, sticker, gif }

/// A single recently used emoji, sticker, or GIF entry.
class RecentMediaItem {
  final RecentMediaKind kind;
  final String id;
  final String title;
  final String previewUrl;
  final String mediaUrl;

  const RecentMediaItem({
    required this.kind,
    required this.id,
    required this.title,
    required this.previewUrl,
    required this.mediaUrl,
  });

  bool get isGif => kind == RecentMediaKind.gif;

  StickerLayer toLayer() => StickerLayer(
        id: LayerUtils.generateUniqueId(isGif ? 'gif' : 'sticker'),
        url: mediaUrl,
        isGif: isGif,
      );

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'id': id,
        'title': title,
        'previewUrl': previewUrl,
        'mediaUrl': mediaUrl,
      };

  factory RecentMediaItem.fromJson(Map<String, dynamic> json) {
    final kindName = json['kind']?.toString() ?? 'sticker';
    final kind = RecentMediaKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => RecentMediaKind.sticker,
    );
    final mediaUrl = json['mediaUrl']?.toString() ?? '';
    return RecentMediaItem(
      kind: kind,
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      previewUrl: json['previewUrl']?.toString() ?? mediaUrl,
      mediaUrl: mediaUrl,
    );
  }
}

/// Lightweight, persistent store for recently used emojis, stickers, and GIFs.
class RecentMediaStore extends ChangeNotifier {
  static final RecentMediaStore instance = RecentMediaStore();
  static const int maxItems = 40;
  static const String _fileName = 'story_editor_recent_media.json';

  final List<RecentMediaItem> _items = [];
  bool _loaded = false;
  bool _loading = false;

  List<RecentMediaItem> get items => List.unmodifiable(_items);

  /// Loads persisted recents once; silently ignores missing platform channels in tests.
  Future<void> ensureLoaded() async {
    if (_loaded || _loading) return;
    _loading = true;
    try {
      final file = await _storageFile();
      if (file != null && await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is List) {
          final loaded = <RecentMediaItem>[];
          for (final entry in raw) {
            if (entry is Map<String, dynamic>) {
              final item = RecentMediaItem.fromJson(entry);
              if (item.mediaUrl.isNotEmpty) loaded.add(item);
            }
          }
          // Preserve items recorded before disk read completed at the front.
          final seen = {for (final i in _items) i.mediaUrl};
          for (final item in loaded) {
            if (seen.add(item.mediaUrl) && _items.length < maxItems) {
              _items.add(item);
            }
          }
          if (loaded.isNotEmpty) notifyListeners();
        }
      }
    } catch (_) {
      // shortcut: in-memory fallback when storage plugin is unavailable (e.g. widget tests).
    } finally {
      _loaded = true;
      _loading = false;
    }
  }

  void recordSticker(StickerDefinition sticker) {
    final trimmed = sticker.content.trim();
    if (trimmed.isEmpty) return;
    final isNetwork = trimmed.startsWith('http://') || trimmed.startsWith('https://');
    final isLocalAsset = sticker.isAsset || trimmed.startsWith('assets/');
    _record(
      RecentMediaItem(
        kind: (isNetwork || isLocalAsset) ? RecentMediaKind.sticker : RecentMediaKind.emoji,
        id: sticker.id,
        title: sticker.name,
        previewUrl: trimmed,
        mediaUrl: trimmed,
      ),
    );
  }

  void recordGif(RemoteGif gif) {
    if (gif.mediaUrl.isEmpty) return;
    _record(
      RecentMediaItem(
        kind: RecentMediaKind.gif,
        id: gif.id,
        title: gif.title,
        previewUrl: gif.previewUrl.isNotEmpty ? gif.previewUrl : gif.mediaUrl,
        mediaUrl: gif.mediaUrl,
      ),
    );
  }

  void recordItem(RecentMediaItem item) => _record(item);

  void _record(RecentMediaItem item) {
    _items.removeWhere((existing) => existing.mediaUrl == item.mediaUrl);
    _items.insert(0, item);
    if (_items.length > maxItems) {
      _items.removeRange(maxItems, _items.length);
    }
    notifyListeners();
    _persist();
  }

  void clear() {
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
    _persist();
  }

  Future<void> _persist() async {
    try {
      final file = await _storageFile();
      if (file == null) return;
      await file.writeAsString(jsonEncode([for (final i in _items) i.toJson()]));
    } catch (_) {
      // Ignore storage errors outside real device runtimes.
    }
  }

  Future<File?> _storageFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }
}
