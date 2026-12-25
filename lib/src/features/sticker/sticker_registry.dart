import '../../elements/story_element.dart';
import 'sticker_layer.dart';

/// Descriptor for a sticker asset.
class StickerDefinition {
  final String id;
  final String name;
  final String category;
  final String content; // Emoji string or SVG/Asset path
  final bool isAsset;

  const StickerDefinition({
    required this.id,
    required this.name,
    required this.category,
    required this.content,
    this.isAsset = false,
  });

  StoryElement createElement({double x = 0.5, double y = 0.5}) {
    return StoryElement(
      id: 'sticker_${DateTime.now().millisecondsSinceEpoch}',
      type: 'sticker',
      x: x,
      y: y,
      width: 0.25,
      height: 0.25,
      data: {
        'sticker': content,
        'isAsset': isAsset,
      },
    );
  }

  StickerLayer createLayer() {
    return StickerLayer(
      id: 'sticker_${DateTime.now().millisecondsSinceEpoch}',
      url: content,
    );
  }
}

/// Central Sticker Registry with categorized sticker packs and search capabilities.
class StickerRegistry {
  static final StickerRegistry instance = StickerRegistry._internal();

  StickerRegistry._internal() {
    _registerDefaultStickers();
  }

  final List<StickerDefinition> _stickers = [];
  final Map<String, List<StickerDefinition>> _byCategory = {};
  final List<(String, StickerDefinition)> _searchIndex = [];

  List<StickerDefinition> get allStickers => List.unmodifiable(_stickers);

  List<String> get categories => [
        'All',
        'Reactions',
        'Emojis',
        'Shapes',
        'Social',
        'Decorative',
      ];

  /// O(1) indexed category lookup.
  List<StickerDefinition> getByCategory(String category) {
    if (category == 'All') return List.unmodifiable(_stickers);
    return List.unmodifiable(_byCategory[category] ?? const []);
  }

  /// Single-pass search against pre-lowercased index tokens (zero per-item lowercasing).
  List<StickerDefinition> search(String query) {
    if (query.isEmpty) return List.unmodifiable(_stickers);
    final lower = query.toLowerCase();
    final out = <StickerDefinition>[];
    for (final (key, sticker) in _searchIndex) {
      if (key.contains(lower)) out.add(sticker);
    }
    return out;
  }

  void register(StickerDefinition sticker) {
    _stickers.add(sticker);
    _byCategory.putIfAbsent(sticker.category, () => []).add(sticker);
    _searchIndex.add(('${sticker.name.toLowerCase()} ${sticker.category.toLowerCase()}', sticker));
  }

  void registerAll(Iterable<StickerDefinition> stickers) {
    for (final sticker in stickers) {
      register(sticker);
    }
  }

  void _registerDefaultStickers() {
    // Reactions
    final reactions = [
      ('fire', 'Fire', '🔥'),
      ('hundred', '100', '💯'),
      ('heart_eyes', 'Heart Eyes', '😍'),
      ('sparkles', 'Sparkles', '✨'),
      ('party', 'Party', '🎉'),
      ('star_struck', 'Star Struck', '🤩'),
      ('rocket', 'Rocket', '🚀'),
      ('thumbs_up', 'Thumbs Up', '👍'),
      ('clapping', 'Applause', '👏'),
      ('mind_blown', 'Mind Blown', '🤯'),
    ];
    for (final r in reactions) {
      register(StickerDefinition(
        id: 'reaction_${r.$1}',
        name: r.$2,
        category: 'Reactions',
        content: r.$3,
      ));
    }

    // Emojis
    final emojis = [
      ('laugh', 'Laughing', '😂'),
      ('sunglasses', 'Cool', '😎'),
      ('kiss', 'Kiss', '😘'),
      ('hug', 'Hug', '🤗'),
      ('crying', 'Crying', '😭'),
      ('sleepy', 'Sleepy', '😴'),
      ('pizza', 'Pizza', '🍕'),
      ('coffee', 'Coffee', '☕'),
      ('palm', 'Palm Tree', '🌴'),
      ('rainbow', 'Rainbow', '🌈'),
      ('zap', 'Lightning', '⚡'),
      ('music_note', 'Music Note', '🎵'),
    ];
    for (final e in emojis) {
      register(StickerDefinition(
        id: 'emoji_${e.$1}',
        name: e.$2,
        category: 'Emojis',
        content: e.$3,
      ));
    }

    // Shapes
    final shapes = [
      ('star', 'Star', '⭐'),
      ('heart', 'Heart', '💖'),
      ('arrow_right', 'Arrow Right', '➡️'),
      ('circle', 'Red Circle', '⭕'),
      ('speech', 'Speech Bubble', '💬'),
      ('diamond', 'Diamond', '💎'),
      ('crown', 'Crown', '👑'),
      ('flower', 'Flower', '🌸'),
    ];
    for (final s in shapes) {
      register(StickerDefinition(
        id: 'shape_${s.$1}',
        name: s.$2,
        category: 'Shapes',
        content: s.$3,
      ));
    }

    // Social
    final social = [
      ('location', 'Location Pin', '📍'),
      ('clock', 'Time', '⏰'),
      ('calendar', 'Date', '📅'),
      ('mention', 'Mention', '@'),
      ('hashtag', 'Hashtag', '#'),
      ('verified', 'Verified Badge', '☑️'),
    ];
    for (final sc in social) {
      register(StickerDefinition(
        id: 'social_${sc.$1}',
        name: sc.$2,
        category: 'Social',
        content: sc.$3,
      ));
    }

    // Decorative
    final decorative = [
      ('ribbon', 'Ribbon', '🎀'),
      ('balloon', 'Balloon', '🎈'),
      ('gift', 'Gift Box', '🎁'),
      ('shades', 'Sunglasses', '🕶️'),
      ('ice_cream', 'Ice Cream', '🍦'),
      ('butterfly', 'Butterfly', '🦋'),
      ('moon', 'Crescent Moon', '🌙'),
      ('sun', 'Sun', '☀️'),
    ];
    for (final d in decorative) {
      register(StickerDefinition(
        id: 'deco_${d.$1}',
        name: d.$2,
        category: 'Decorative',
        content: d.$3,
      ));
    }
  }
}
