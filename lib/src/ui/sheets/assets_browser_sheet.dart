import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/config.dart';
import '../../core/utils/layer_utils.dart';
import '../../features/sticker/sticker_layer.dart';
import '../../features/sticker/sticker_registry.dart';
import '../../media/media_providers.dart';
import '../../media/recent_media_store.dart';
import '../../plugins/editor_plugin.dart';
import '../../plugins/plugin_registry.dart';
import '../../templates/template_registry.dart';
import '../../themes/story_design_tokens.dart';
import '../../tools/tool_registry.dart';
import '../../widgets/hud_primitives.dart';
import '../slots/ui_slot_system.dart';

enum _SheetPage { home, recent, gifs, trending, search }

/// Tagged union representing an interleaved GIF or sticker cell in Search.
class _MixedMediaEntry {
  final RemoteGif? gif;
  final StickerDefinition? sticker;
  final RecentMediaItem? recent;

  const _MixedMediaEntry.gif(RemoteGif this.gif)
      : sticker = null,
        recent = null;
  const _MixedMediaEntry.sticker(StickerDefinition this.sticker)
      : gif = null,
        recent = null;
  const _MixedMediaEntry.recent(RecentMediaItem this.recent)
      : gif = null,
        sticker = null;

  String get dedupeKey =>
      gif?.mediaUrl ?? sticker?.content ?? recent?.mediaUrl ?? '';
}

/// Dismissable scrollable bottom sheet housing Widgets, Plugins, Stickers,
/// and internal sub-pages for `Recently used` and mixed `Search`.
class AssetsBrowserSheet extends StatefulWidget {
  final StoryEditorController controller;
  final PluginRegistry? pluginRegistry;

  const AssetsBrowserSheet({
    super.key,
    required this.controller,
    this.pluginRegistry,
  });

  static Future<void> show(
    BuildContext context,
    StoryEditorController controller, {
    PluginRegistry? pluginRegistry,
  }) async {
    controller.setOverlayActive(true);
    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        isDismissible: true,
        enableDrag: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.42),
        builder: (_) => AssetsBrowserSheet(
          controller: controller,
          pluginRegistry: pluginRegistry,
        ),
      );
    } finally {
      controller.setOverlayActive(false);
    }
  }

  @override
  State<AssetsBrowserSheet> createState() => _AssetsBrowserSheetState();
}

class _AssetsBrowserSheetState extends State<AssetsBrowserSheet> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _searchDebounce;
  String _selectedCategory = 'All';
  _SheetPage _page = _SheetPage.home;
  bool _navigatingForward = true;
  late final int _shuffleSeed = DateTime.now().microsecondsSinceEpoch;

  List<RemoteGif> _remoteGifs = const [];
  String? _gifNextCursor;
  bool _gifLoading = false;
  bool _gifLoadingMore = false;
  String? _gifError;

  List<StickerDefinition> _remoteStickers = const [];
  String? _stickerNextCursor;
  bool _stickerLoading = false;
  bool _stickerLoadingMore = false;
  String? _stickerError;

  final Map<String, Widget?> _pluginPreviewCache = {};

  GifProvider? get _gifProvider => MediaProviderRegistry.instance.gifProviders.firstOrNull;
  StickerProvider? get _stickerProvider =>
      MediaProviderRegistry.instance.stickerProviders.firstOrNull;

  @override
  void initState() {
    super.initState();
    RecentMediaStore.instance.ensureLoaded();
    _loadRemoteGifs();
    _loadRemoteStickers();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchFocus.dispose();
    _search.dispose();
    super.dispose();
  }

  void _openPage(_SheetPage target) {
    if (_page == target) return;
    HapticFeedback.selectionClick();
    setState(() {
      _navigatingForward = target != _SheetPage.home;
      _page = target;
    });
    if (target == _SheetPage.search) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _page == _SheetPage.search) _searchFocus.requestFocus();
      });
    }
  }

  void _backToHome() {
    if (_page == _SheetPage.home) return;
    HapticFeedback.selectionClick();
    final wasSearch = _page == _SheetPage.search;
    _searchFocus.unfocus();
    setState(() {
      _navigatingForward = false;
      _page = _SheetPage.home;
      if (wasSearch && _search.text.isNotEmpty) {
        _search.clear();
      }
    });
    if (wasSearch) {
      _searchDebounce?.cancel();
      _loadRemoteGifs();
      _loadRemoteStickers();
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _loadRemoteGifs();
      _loadRemoteStickers();
    });
  }

  Future<void> _loadRemoteGifs({bool loadMore = false}) async {
    final provider = _gifProvider;
    if (provider == null) return;
    if (loadMore && (_gifLoadingMore || _gifNextCursor == null)) return;

    final query = _search.text.trim();
    setState(() {
      if (loadMore) {
        _gifLoadingMore = true;
      } else {
        _gifLoading = true;
        _gifError = null;
      }
    });
    try {
      final cursor = loadMore ? _gifNextCursor : null;
      final page = query.isEmpty
          ? await provider.trending(limit: 12, cursor: cursor)
          : await provider.search(query, limit: 24, cursor: cursor);
      if (!mounted || query != _search.text.trim()) return;
      setState(() {
        _remoteGifs = loadMore ? [..._remoteGifs, ...page.data] : page.data;
        _gifNextCursor = page.hasNext ? page.nextCursor : null;
        _gifLoading = false;
        _gifLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _gifError = 'Could not load GIFs';
        _gifLoading = false;
        _gifLoadingMore = false;
      });
    }
  }

  Future<void> _loadRemoteStickers({bool loadMore = false}) async {
    final provider = _stickerProvider;
    if (provider == null) return;
    if (loadMore && (_stickerLoadingMore || _stickerNextCursor == null)) return;

    final query = _search.text.trim();
    final category = _selectedCategory;
    setState(() {
      if (loadMore) {
        _stickerLoadingMore = true;
      } else {
        _stickerLoading = true;
        _stickerError = null;
      }
    });
    try {
      final cursor = loadMore ? _stickerNextCursor : null;
      final page = query.isEmpty
          ? await provider.byCategory(category, limit: 16, cursor: cursor)
          : await provider.search(query, limit: 24, cursor: cursor);
      if (!mounted || query != _search.text.trim() || category != _selectedCategory) return;
      setState(() {
        _remoteStickers = loadMore ? [..._remoteStickers, ...page.data] : page.data;
        _stickerNextCursor = page.hasNext ? page.nextCursor : null;
        _stickerLoading = false;
        _stickerLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stickerError = 'Could not load online stickers';
        _stickerLoading = false;
        _stickerLoadingMore = false;
      });
    }
  }

  void _pickSticker(StickerDefinition sticker) {
    HapticFeedback.selectionClick();
    RecentMediaStore.instance.recordSticker(sticker);
    Navigator.pop(context);
    widget.controller.addLayer(sticker.createLayer());
  }

  void _pickGif(RemoteGif gif) {
    HapticFeedback.selectionClick();
    RecentMediaStore.instance.recordGif(gif);
    Navigator.pop(context);
    widget.controller.addLayer(
      StickerLayer(
        id: LayerUtils.generateUniqueId('gif'),
        url: gif.mediaUrl,
        isGif: true,
      ),
    );
  }

  void _pickRecent(RecentMediaItem item) {
    HapticFeedback.selectionClick();
    RecentMediaStore.instance.recordItem(item);
    Navigator.pop(context);
    widget.controller.addLayer(item.toLayer());
  }

  List<EditorPlugin> _widgetPlugins(BuildContext context) {
    final config = StoryEditorConfig.of(context);
    final registry = widget.pluginRegistry ?? PluginRegistry.instance;
    return registry.plugins.where((plugin) {
      if (plugin.id == 'text' || plugin.id == 'drawing' || plugin.id == 'sticker') {
        return false;
      }
      return switch (plugin.id) {
        'image' => config.enableImage,
        'timer' => config.enableTimer,
        'polls' => config.enablePolls,
        'music' => config.enableMusic,
        _ => true,
      };
    }).toList();
  }

  Color _accentForPlugin(String id) => switch (id) {
        'music' => StoryDesignTokens.trimPink,
        'image' => StoryDesignTokens.friends,
        'location' => const Color(0xFF5E5CE6),
        'link' => StoryDesignTokens.azure,
        'datetime' => StoryDesignTokens.inkInverse,
        'question' => const Color(0xFFBF5AF2),
        'emoji_slider' => StoryDesignTokens.trimPink,
        'countdown' => const Color(0xFFF97316),
        'reaction' => StoryDesignTokens.trimPink,
        'timer' => StoryDesignTokens.trimPink,
        'polls' => StoryDesignTokens.azure,
        _ => StoryDesignTokens.inkSecondary,
      };

  static int _widgetGroup(String id) => switch (id) {
        'location' || 'link' || 'datetime' => 0,
        'image' || 'timer' || 'countdown' || 'reaction' => 1,
        _ => 2,
      };

  static int _widgetRank(String id) => switch (id) {
        'location' => 0,
        'link' => 1,
        'datetime' => 2,
        'image' => 0,
        'timer' => 1,
        'countdown' => 2,
        'reaction' => 3,
        'polls' => 0,
        'question' => 1,
        'emoji_slider' => 2,
        _ => 10,
      };

  String get _searchHint =>
      _gifProvider?.id == 'klipy_gifs' ? 'Search KLIPY' : 'Search';

  List<_MixedMediaEntry> _buildMixedSearchEntries({
    required String query,
    required List<RecentMediaItem> recents,
  }) {
    final seen = <String>{};
    final out = <_MixedMediaEntry>[];

    void add(_MixedMediaEntry entry) {
      if (entry.dedupeKey.isNotEmpty && seen.add(entry.dedupeKey)) {
        out.add(entry);
      }
    }

    if (query.isEmpty) {
      // Surface recent GIFs/stickers first, then shuffled trending GIFs & stickers.
      for (final r in recents) {
        if (r.kind != RecentMediaKind.emoji) add(_MixedMediaEntry.recent(r));
      }
      final gifs = List<RemoteGif>.of(_remoteGifs);
      final stickers = List<StickerDefinition>.of(_remoteStickers);
      final rng = math.Random(_shuffleSeed);
      gifs.shuffle(rng);
      stickers.shuffle(rng);
      final maxLen = math.max(gifs.length, stickers.length);
      for (int i = 0; i < maxLen; i++) {
        if (i < gifs.length) add(_MixedMediaEntry.gif(gifs[i]));
        if (i < stickers.length) add(_MixedMediaEntry.sticker(stickers[i]));
      }
      return out;
    }

    final maxLen = math.max(_remoteGifs.length, _remoteStickers.length);
    for (int i = 0; i < maxLen; i++) {
      if (i < _remoteGifs.length) add(_MixedMediaEntry.gif(_remoteGifs[i]));
      if (i < _remoteStickers.length) add(_MixedMediaEntry.sticker(_remoteStickers[i]));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return PopScope(
      canPop: _page == _SheetPage.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page != _SheetPage.home) {
          _backToHome();
        }
      },
      child: FractionallySizedBox(
        heightFactor: 0.78,
        child: StoryModalSheet(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Expanded(
            child: ListenableBuilder(
              listenable: RecentMediaStore.instance,
              builder: (context, _) {
                final recents = RecentMediaStore.instance.items;
                final pageWidget = switch (_page) {
                  _SheetPage.home => KeyedSubtree(
                      key: const ValueKey('sheet_home'),
                      child: _buildHomePage(context, recents),
                    ),
                  _SheetPage.recent => KeyedSubtree(
                      key: const ValueKey('sheet_recent'),
                      child: _buildRecentPage(recents),
                    ),
                  _SheetPage.gifs => KeyedSubtree(
                      key: const ValueKey('sheet_gifs'),
                      child: _buildGifsPage(),
                    ),
                  _SheetPage.trending => KeyedSubtree(
                      key: const ValueKey('sheet_trending'),
                      child: _buildTrendingPage(),
                    ),
                  _SheetPage.search => KeyedSubtree(
                      key: const ValueKey('sheet_search'),
                      child: _buildSearchPage(recents),
                    ),
                };

                return AnimatedSwitcher(
                  duration: disableAnimations
                      ? StoryDesignTokens.motionMicro
                      : StoryDesignTokens.motionStandard,
                  switchInCurve: StoryDesignTokens.curveSheet,
                  switchOutCurve: StoryDesignTokens.curveStandard,
                  transitionBuilder: (child, anim) {
                    if (disableAnimations) {
                      return FadeTransition(opacity: anim, child: child);
                    }
                    final beginX = _navigatingForward ? 0.08 : -0.08;
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(beginX, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    );
                  },
                  child: pageWidget,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget? _resolvePluginPreview(BuildContext context, EditorPlugin plugin) {
    if (_pluginPreviewCache.containsKey(plugin.id)) {
      return _pluginPreviewCache[plugin.id];
    }
    Widget? preview;
    try {
      preview = plugin.buildPreview(context) ??
          plugin.buildLayer(context, plugin.createLayer());
      if (preview is SizedBox &&
          preview.child == null &&
          (preview.width == 0 || preview.height == 0)) {
        preview = null;
      }
    } catch (_) {
      preview = null;
    }
    _pluginPreviewCache[plugin.id] = preview;
    return preview;
  }

  Widget _buildHomePage(BuildContext context, List<RecentMediaItem> recents) {
    final templates = TemplateRegistry.instance.allTemplates;
    final stickerRegistry = StickerRegistry.instance;
    final stickers = stickerRegistry.getByCategory(_selectedCategory);
    final categories = stickerRegistry.categories.take(5).toList();
    final controller = widget.controller;
    final displayStyle = StoryEditorConfig.of(context).widgetDisplayStyle;

    final pluginTiles = _widgetPlugins(context)
        .map(
          (plugin) => _WidgetItem(
            id: plugin.id,
            icon: plugin.icon,
            title: plugin.name.toUpperCase(),
            color: _accentForPlugin(plugin.id),
            preview: displayStyle == WidgetDisplayStyle.preview
                ? _resolvePluginPreview(context, plugin)
                : null,
            onTap: () async {
              final nav = Navigator.of(context);
              final parentContext = nav.context;
              nav.pop();
              await plugin.onTap(parentContext, controller);
            },
          ),
        )
        .toList();

    final allWidgetTiles = pluginTiles;
    final previewGroups = <List<_WidgetItem>>[[], [], []];
    if (displayStyle == WidgetDisplayStyle.preview) {
      for (final item in allWidgetTiles) {
        previewGroups[_widgetGroup(item.id)].add(item);
      }
      for (final group in previewGroups) {
        group.sort((a, b) => _widgetRank(a.id).compareTo(_widgetRank(b.id)));
      }
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // Search trigger pill -> pushes dedicated Search sub-page
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openPage(_SheetPage.search),
          child: LiquidGlassSurface(
            tier: GlassTier.thin,
            borderRadius: StoryDesignTokens.radiusPill,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                const Icon(LucideIcons.search,
                    size: 17, color: StoryDesignTokens.inkSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _searchHint,
                    style: StoryDesignTokens.uiStyle(
                      14,
                      color: StoryDesignTokens.inkMuted,
                      weight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Widgets & Plugins (actual UI previews by default, or icon+label pills)
        if (allWidgetTiles.isNotEmpty) ...[
          Text(
            'Widgets & Plugins',
            style: StoryDesignTokens.uiStyle(15, weight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          if (displayStyle == WidgetDisplayStyle.preview)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final group in previewGroups.where((g) => g.isNotEmpty))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: group
                          .map((item) => _WidgetPreviewItem(item: item))
                          .toList(),
                    ),
                  ),
              ],
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: allWidgetTiles.map((item) => _WidgetPill(item: item)).toList(),
            ),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: ToolRegistry.instance,
            builder: (toolCtx, _) {
              final tools = ToolRegistry.instance.allTools
                  .where((t) => t.isAvailable?.call(toolCtx, controller) ?? true)
                  .toList();
              if (tools.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: tools
                      .map(
                        (tool) => _WidgetPill(
                          item: _WidgetItem(
                            id: tool.id,
                            icon: tool.icon,
                            title: tool.name.toUpperCase(),
                            color: StoryDesignTokens.azureGlow,
                            onTap: () {
                              final nav = Navigator.of(toolCtx);
                              final parentCtx = nav.context;
                              nav.pop();
                              ToolRegistry.instance
                                  .trigger(tool.id, parentCtx, controller);
                            },
                          ),
                        ),
                      )
                      .toList(),
                ),
              );
            },
          ),
          const UISlotView(slot: 'editor-toolbar', direction: Axis.horizontal),
          const SizedBox(height: 16),
        ],

        // Horizontal trays: Recently used (folder -> sub-page), GIFs, Trending
        SizedBox(
          height: 156,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _RecentTrayCard(
                items: recents.take(4).toList(),
                onOpen: () => _openPage(_SheetPage.recent),
              ),
              const SizedBox(width: 12),
              _StickerTrayCard(
                title: 'GIFs',
                stickers: _remoteGifs.isEmpty ? stickers.skip(2).take(4).toList() : const [],
                gifs: _remoteGifs.take(4).toList(),
                loading: _gifLoading && _remoteGifs.isEmpty,
                grid: true,
                onOpen: () => _openPage(_SheetPage.gifs),
              ),
              const SizedBox(width: 12),
              _StickerTrayCard(
                title: 'Trending',
                stickers: _remoteStickers.isNotEmpty
                    ? _remoteStickers.take(4).toList()
                    : stickers.skip(6).take(4).toList(),
                loading: _stickerLoading && _remoteStickers.isEmpty,
                grid: true,
                onOpen: () => _openPage(_SheetPage.trending),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Category pills
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final cat = categories[idx];
              final active = _selectedCategory == cat;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedCategory = cat);
                  _loadRemoteStickers();
                },
                child: LiquidGlassSurface(
                  tier: active ? GlassTier.azure : GlassTier.thin,
                  borderRadius: StoryDesignTokens.radiusPill,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  height: 32,
                  child: Center(
                    child: Text(
                      cat,
                      style: StoryDesignTokens.uiStyle(
                        12,
                        color: StoryDesignTokens.inkPrimary,
                        weight: active ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // Local Stickers 4-col grid
        Text(
          'Stickers',
          style: StoryDesignTokens.uiStyle(15, weight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.65,
          ),
          itemCount: stickers.length,
          itemBuilder: (_, idx) {
            final sticker = stickers[idx];
            return GestureDetector(
              onTap: () => _pickSticker(sticker),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: StoryDesignTokens.graphite,
                  borderRadius: BorderRadius.circular(StoryDesignTokens.radiusTile),
                  border: StoryDesignTokens.hairlineBorder(0.08),
                ),
                child: _StickerGlyph(sticker.content, size: 28),
              ),
            );
          },
        ),

        // Remote GIFs section
        if (_gifProvider != null) ...[
          const SizedBox(height: 18),
          Text(
            'GIFs',
            style: StoryDesignTokens.uiStyle(15, weight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (_gifLoading && _remoteGifs.isEmpty)
            const _LoadingBlock()
          else if (_gifError != null && _remoteGifs.isEmpty)
            _ProviderErrorRow(message: _gifError!, onRetry: _loadRemoteGifs)
          else if (_remoteGifs.isNotEmpty) ...[
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.0,
              ),
              itemCount: _remoteGifs.length,
              itemBuilder: (_, idx) => _GifCell(
                gif: _remoteGifs[idx],
                onTap: () => _pickGif(_remoteGifs[idx]),
              ),
            ),
            if (_gifNextCursor != null) ...[
              const SizedBox(height: 10),
              Center(
                child: GlassPillButton(
                  label: _gifLoadingMore ? 'Loading…' : 'Load more GIFs',
                  tier: GlassTier.thin,
                  height: 36,
                  fontSize: 12,
                  onPressed: _gifLoadingMore ? null : () => _loadRemoteGifs(loadMore: true),
                ),
              ),
            ],
          ],
        ],

        // Remote Stickers section
        if (_stickerProvider != null) ...[
          const SizedBox(height: 18),
          Text(
            'Online Stickers',
            style: StoryDesignTokens.uiStyle(15, weight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (_stickerLoading && _remoteStickers.isEmpty)
            const _LoadingBlock()
          else if (_stickerError != null && _remoteStickers.isEmpty)
            _ProviderErrorRow(message: _stickerError!, onRetry: _loadRemoteStickers)
          else if (_remoteStickers.isNotEmpty) ...[
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.0,
              ),
              itemCount: _remoteStickers.length,
              itemBuilder: (_, idx) {
                final sticker = _remoteStickers[idx];
                return GestureDetector(
                  onTap: () => _pickSticker(sticker),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: StoryDesignTokens.graphite,
                      borderRadius: BorderRadius.circular(StoryDesignTokens.radiusTile),
                      border: StoryDesignTokens.hairlineBorder(0.08),
                    ),
                    child: _StickerGlyph(sticker.content, size: 38),
                  ),
                );
              },
            ),
            if (_stickerNextCursor != null) ...[
              const SizedBox(height: 10),
              Center(
                child: GlassPillButton(
                  label: _stickerLoadingMore ? 'Loading…' : 'Load more stickers',
                  tier: GlassTier.thin,
                  height: 36,
                  fontSize: 12,
                  onPressed: _stickerLoadingMore
                      ? null
                      : () => _loadRemoteStickers(loadMore: true),
                ),
              ),
            ],
          ],
        ],

        // Story Templates strip
        const SizedBox(height: 18),
        Text(
          'Story Templates',
          style: StoryDesignTokens.uiStyle(15, weight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: templates.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, idx) {
              final t = templates[idx];
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.pop(context);
                  controller.loadDocument(t.createDocument());
                },
                child: Container(
                  width: 92,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: t.gradientColors.map((c) => Color(c)).toList(),
                    ),
                    border: StoryDesignTokens.hairlineBorder(0.10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(t.icon, size: 15, color: Colors.white),
                      ),
                      const Spacer(),
                      Text(
                        t.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: StoryDesignTokens.uiStyle(
                          11.5,
                          color: Colors.white,
                          weight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        t.category.toUpperCase(),
                        maxLines: 1,
                        style: StoryDesignTokens.monoStyle(
                          8,
                          color: Colors.white.withValues(alpha: 0.78),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildGifsPage() {
    final fallbackStickers = StickerRegistry.instance.allStickers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SubPageHeader(title: 'GIFs', onBack: _backToHome),
        const SizedBox(height: 14),
        Expanded(
          child: _gifLoading && _remoteGifs.isEmpty
              ? const _LoadingBlock()
              : _gifError != null && _remoteGifs.isEmpty
                  ? _ProviderErrorRow(message: _gifError!, onRetry: _loadRemoteGifs)
                  : _remoteGifs.isNotEmpty
                      ? CustomScrollView(
                          slivers: [
                            SliverGrid.builder(
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 1.0,
                              ),
                              itemCount: _remoteGifs.length,
                              itemBuilder: (_, idx) => _GifCell(
                                gif: _remoteGifs[idx],
                                onTap: () => _pickGif(_remoteGifs[idx]),
                              ),
                            ),
                            if (_gifNextCursor != null)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  child: Center(
                                    child: GlassPillButton(
                                      label: _gifLoadingMore ? 'Loading…' : 'Load more GIFs',
                                      tier: GlassTier.thin,
                                      height: 36,
                                      fontSize: 12,
                                      onPressed: _gifLoadingMore
                                          ? null
                                          : () => _loadRemoteGifs(loadMore: true),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        )
                      : GridView.builder(
                          padding: EdgeInsets.zero,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 1.0,
                          ),
                          itemCount: fallbackStickers.length,
                          itemBuilder: (_, idx) => _StickerGridTile(
                            sticker: fallbackStickers[idx],
                            onTap: () => _pickSticker(fallbackStickers[idx]),
                          ),
                        ),
        ),
      ],
    );
  }

  Widget _buildTrendingPage() {
    final items = _remoteStickers.isNotEmpty
        ? _remoteStickers
        : StickerRegistry.instance.allStickers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SubPageHeader(title: 'Trending', onBack: _backToHome),
        const SizedBox(height: 14),
        Expanded(
          child: _stickerLoading && _remoteStickers.isEmpty
              ? const _LoadingBlock()
              : _stickerError != null && _remoteStickers.isEmpty
                  ? _ProviderErrorRow(
                      message: _stickerError!,
                      onRetry: _loadRemoteStickers,
                    )
                  : CustomScrollView(
                      slivers: [
                        SliverGrid.builder(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 1.0,
                          ),
                          itemCount: items.length,
                          itemBuilder: (_, idx) => _StickerGridTile(
                            sticker: items[idx],
                            onTap: () => _pickSticker(items[idx]),
                          ),
                        ),
                        if (_stickerNextCursor != null)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Center(
                                child: GlassPillButton(
                                  label: _stickerLoadingMore
                                      ? 'Loading…'
                                      : 'Load more stickers',
                                  tier: GlassTier.thin,
                                  height: 36,
                                  fontSize: 12,
                                  onPressed: _stickerLoadingMore
                                      ? null
                                      : () => _loadRemoteStickers(loadMore: true),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _buildRecentPage(List<RecentMediaItem> recents) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SubPageHeader(
          title: 'Recently used',
          onBack: _backToHome,
          trailing: recents.isNotEmpty
              ? TextButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    RecentMediaStore.instance.clear();
                  },
                  child: Text(
                    'Clear',
                    style: StoryDesignTokens.uiStyle(
                      13,
                      color: StoryDesignTokens.azureGlow,
                      weight: FontWeight.w600,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 14),
        Expanded(
          child: recents.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.clock,
                        size: 32,
                        color: StoryDesignTokens.inkMuted,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Nothing here yet',
                        style: StoryDesignTokens.uiStyle(
                          14,
                          color: StoryDesignTokens.inkMuted,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: EdgeInsets.zero,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: recents.length,
                  itemBuilder: (_, idx) => _RecentGridTile(
                    item: recents[idx],
                    onTap: () => _pickRecent(recents[idx]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSearchPage(List<RecentMediaItem> recents) {
    final query = _search.text.trim();
    final emojis = query.isNotEmpty
        ? StickerRegistry.instance.search(query)
        : StickerRegistry.instance.allStickers;
    final mixed = _buildMixedSearchEntries(query: query, recents: recents);
    final isLoadingInitial = (_gifLoading || _stickerLoading) && mixed.isEmpty;
    final hasAnyError = (_gifError != null || _stickerError != null) && mixed.isEmpty;
    final canLoadMore = _gifNextCursor != null || _stickerNextCursor != null;
    final loadingMore = _gifLoadingMore || _stickerLoadingMore;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Back + live search bar
        Row(
          children: [
            GlassCircleButton(
              icon: LucideIcons.chevronLeft,
              tooltip: 'Back',
              tier: GlassTier.thin,
              size: 40,
              iconSize: 19,
              useBlur: false,
              onPressed: _backToHome,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: LiquidGlassSurface(
                tier: GlassTier.thin,
                borderRadius: StoryDesignTokens.radiusPill,
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                useBlur: false,
                child: Row(
                  children: [
                    const Icon(LucideIcons.search,
                        size: 17, color: StoryDesignTokens.inkSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _search,
                        focusNode: _searchFocus,
                        onChanged: _onSearchChanged,
                        style: StoryDesignTokens.uiStyle(14, weight: FontWeight.w400),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isCollapsed: true,
                          hintText: _searchHint,
                          hintStyle: StoryDesignTokens.uiStyle(
                            14,
                            color: StoryDesignTokens.inkMuted,
                            weight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                    if (query.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _search.clear();
                          _onSearchChanged('');
                        },
                        child: const Icon(LucideIcons.x,
                            size: 16, color: StoryDesignTokens.inkSecondary),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // Scrollable horizontal emoji strip
        if (emojis.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: emojis.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final emoji = emojis[idx];
                return GestureDetector(
                  onTap: () => _pickSticker(emoji),
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: StoryDesignTokens.graphite,
                      borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
                      border: StoryDesignTokens.hairlineBorder(0.08),
                    ),
                    child: _StickerGlyph(emoji.content, size: 28),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 12),

        // Whole-page mixed GIFs + Stickers grid
        Expanded(
          child: isLoadingInitial
              ? const _LoadingBlock()
              : hasAnyError
                  ? _ProviderErrorRow(
                      message: _gifError ?? _stickerError ?? 'Could not load results',
                      onRetry: () {
                        _loadRemoteGifs();
                        _loadRemoteStickers();
                      },
                    )
                  : mixed.isEmpty
                      ? Center(
                          child: Text(
                            query.isEmpty ? 'No GIFs or stickers' : 'No results',
                            style: StoryDesignTokens.uiStyle(
                              14,
                              color: StoryDesignTokens.inkMuted,
                            ),
                          ),
                        )
                      : CustomScrollView(
                          slivers: [
                            SliverGrid.builder(
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 1.0,
                              ),
                              itemCount: mixed.length,
                              itemBuilder: (_, idx) {
                                final entry = mixed[idx];
                                if (entry.gif != null) {
                                  return _GifCell(
                                    gif: entry.gif!,
                                    onTap: () => _pickGif(entry.gif!),
                                  );
                                }
                                if (entry.recent != null) {
                                  return _RecentGridTile(
                                    item: entry.recent!,
                                    onTap: () => _pickRecent(entry.recent!),
                                  );
                                }
                                final sticker = entry.sticker!;
                                return GestureDetector(
                                  onTap: () => _pickSticker(sticker),
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: StoryDesignTokens.graphite,
                                      borderRadius: BorderRadius.circular(
                                        StoryDesignTokens.radiusTile,
                                      ),
                                      border: StoryDesignTokens.hairlineBorder(0.08),
                                    ),
                                    child: _StickerGlyph(sticker.content, size: 64),
                                  ),
                                );
                              },
                            ),
                            if (canLoadMore)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  child: Center(
                                    child: GlassPillButton(
                                      label: loadingMore ? 'Loading…' : 'Load more',
                                      tier: GlassTier.thin,
                                      height: 36,
                                      fontSize: 12,
                                      onPressed: loadingMore
                                          ? null
                                          : () {
                                              if (_gifNextCursor != null) {
                                                _loadRemoteGifs(loadMore: true);
                                              }
                                              if (_stickerNextCursor != null) {
                                                _loadRemoteStickers(loadMore: true);
                                              }
                                            },
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
        ),
      ],
    );
  }
}

class _LoadingBlock extends StatelessWidget {
  const _LoadingBlock();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: StoryDesignTokens.azure,
          ),
        ),
      ),
    );
  }
}

class _WidgetItem {
  final String id;
  final IconData icon;
  final String title;
  final Color color;
  final Widget? preview;
  final VoidCallback onTap;

  const _WidgetItem({
    required this.id,
    required this.icon,
    required this.title,
    required this.color,
    this.preview,
    required this.onTap,
  });
}

class _RecentTrayCard extends StatelessWidget {
  final List<RecentMediaItem> items;
  final VoidCallback onOpen;

  const _RecentTrayCard({required this.items, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: SizedBox(
        width: 152,
        child: Column(
          children: [
            Expanded(
              child: LiquidGlassSurface(
                tier: GlassTier.thin,
                borderRadius: 26,
                padding: const EdgeInsets.all(10),
                useBlur: false,
                child: items.isEmpty
                    ? const Center(
                        child: Icon(
                          LucideIcons.clock,
                          color: StoryDesignTokens.inkMuted,
                          size: 24,
                        ),
                      )
                    : GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                        itemCount: items.length,
                        itemBuilder: (_, i) => _RecentPreview(item: items[i]),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Recently used',
              style: StoryDesignTokens.uiStyle(
                12,
                color: StoryDesignTokens.inkSecondary,
                weight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentPreview extends StatelessWidget {
  final RecentMediaItem item;
  const _RecentPreview({required this.item});

  @override
  Widget build(BuildContext context) {
    if (item.isGif) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: ColoredBox(
          color: Colors.white.withValues(alpha: 0.08),
          child: Image.network(
            item.previewUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(
              LucideIcons.imageOff,
              size: 16,
              color: StoryDesignTokens.inkMuted,
            ),
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: StoryDesignTokens.hairlineBorder(0.08),
      ),
      child: _StickerGlyph(item.previewUrl, size: 28),
    );
  }
}

class _RecentGridTile extends StatelessWidget {
  final RecentMediaItem item;
  final VoidCallback onTap;

  const _RecentGridTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: item.isGif
          ? ClipRRect(
              borderRadius: BorderRadius.circular(StoryDesignTokens.radiusTile),
              child: ColoredBox(
                color: StoryDesignTokens.graphite,
                child: Image.network(
                  item.previewUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(
                    LucideIcons.imageOff,
                    size: 18,
                    color: StoryDesignTokens.inkMuted,
                  ),
                ),
              ),
            )
          : Container(
              padding: const EdgeInsets.all(8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: StoryDesignTokens.graphite,
                borderRadius: BorderRadius.circular(StoryDesignTokens.radiusTile),
                border: StoryDesignTokens.hairlineBorder(0.08),
              ),
              child: _StickerGlyph(item.previewUrl, size: 42),
            ),
    );
  }
}

class _GifCell extends StatelessWidget {
  final RemoteGif gif;
  final VoidCallback onTap;

  const _GifCell({required this.gif, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusTile),
        child: ColoredBox(
          color: StoryDesignTokens.graphite,
          child: Image.network(
            gif.previewUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(
              LucideIcons.imageOff,
              size: 18,
              color: StoryDesignTokens.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _SubPageHeader extends StatelessWidget {
  final String title;
  final VoidCallback onBack;
  final Widget? trailing;

  const _SubPageHeader({
    required this.title,
    required this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GlassCircleButton(
          icon: LucideIcons.chevronLeft,
          tooltip: 'Back',
          tier: GlassTier.thin,
          size: 40,
          iconSize: 19,
          useBlur: false,
          onPressed: onBack,
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

class _StickerGridTile extends StatelessWidget {
  final StickerDefinition sticker;
  final VoidCallback onTap;

  const _StickerGridTile({required this.sticker, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: StoryDesignTokens.graphite,
          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusTile),
          border: StoryDesignTokens.hairlineBorder(0.08),
        ),
        child: _StickerGlyph(sticker.content, size: 42),
      ),
    );
  }
}

class _StickerTrayCard extends StatelessWidget {
  final String title;
  final List<StickerDefinition> stickers;
  final List<RemoteGif> gifs;
  final bool loading;
  final bool grid;
  final VoidCallback onOpen;

  const _StickerTrayCard({
    required this.title,
    required this.stickers,
    this.gifs = const [],
    this.loading = false,
    this.grid = false,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final hasGifs = gifs.isNotEmpty;
    final count = hasGifs ? gifs.length.clamp(0, 4) : stickers.length.clamp(0, grid ? 4 : 2);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: SizedBox(
        width: 152,
        child: Column(
          children: [
            Expanded(
              child: LiquidGlassSurface(
                tier: GlassTier.thin,
                borderRadius: 26,
                padding: const EdgeInsets.all(10),
                useBlur: false,
                child: loading
                    ? const Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: StoryDesignTokens.azure,
                          ),
                        ),
                      )
                    : count == 0
                        ? const Center(
                            child: Icon(
                              LucideIcons.sparkles,
                              color: StoryDesignTokens.inkMuted,
                              size: 22,
                            ),
                          )
                        : IgnorePointer(
                            child: grid
                                ? GridView.builder(
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 8,
                                      crossAxisSpacing: 8,
                                    ),
                                    itemCount: count,
                                    itemBuilder: (_, i) => hasGifs
                                        ? _gifTile(gifs[i])
                                        : _trayTile(stickers[i]),
                                  )
                                : Row(
                                    children: [
                                      for (int i = 0; i < count; i++) ...[
                                        if (i > 0) const SizedBox(width: 8),
                                        Expanded(child: _trayTile(stickers[i])),
                                      ],
                                    ],
                                  ),
                          ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: StoryDesignTokens.uiStyle(
                12,
                color: StoryDesignTokens.inkSecondary,
                weight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gifTile(RemoteGif gif) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: Colors.white.withValues(alpha: 0.08),
        child: Image.network(
          gif.previewUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(
            LucideIcons.imageOff,
            size: 16,
            color: StoryDesignTokens.inkMuted,
          ),
        ),
      ),
    );
  }

  Widget _trayTile(StickerDefinition sticker) {
    return Container(
      padding: const EdgeInsets.all(4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: StoryDesignTokens.hairlineBorder(0.08),
      ),
      child: _StickerGlyph(sticker.content, size: 28),
    );
  }
}

class _StickerGlyph extends StatelessWidget {
  final String content;
  final double size;

  const _StickerGlyph(this.content, {required this.size});

  @override
  Widget build(BuildContext context) {
    final trimmed = content.trim();
    final isNetwork = trimmed.startsWith('http://') || trimmed.startsWith('https://');
    if (isNetwork && trimmed.toLowerCase().endsWith('.svg')) {
      return SvgPicture.network(
        trimmed,
        width: size,
        height: size,
        placeholderBuilder: (_) => const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 1.5, color: StoryDesignTokens.azure),
        ),
      );
    }
    if (isNetwork) {
      return Image.network(
        trimmed,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const Icon(
          LucideIcons.imageOff,
          size: 16,
          color: StoryDesignTokens.inkMuted,
        ),
      );
    }
    return Text(trimmed, style: TextStyle(fontSize: size * 0.78));
  }
}

class _ProviderErrorRow extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ProviderErrorRow({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: StoryDesignTokens.graphite,
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusTile),
        border: StoryDesignTokens.hairlineBorder(0.08),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: StoryDesignTokens.uiStyle(12.5, color: StoryDesignTokens.inkSecondary),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              'Retry',
              style: StoryDesignTokens.uiStyle(
                12.5,
                color: StoryDesignTokens.azureGlow,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WidgetPreviewItem extends StatelessWidget {
  final _WidgetItem item;

  const _WidgetPreviewItem({required this.item});

  BoxConstraints get _constraints => switch (item.id) {
        'image' => const BoxConstraints(
            maxWidth: 120,
            maxHeight: 76,
          ),
        'location' || 'link' || 'datetime' => const BoxConstraints(
            maxWidth: 160,
            maxHeight: 46,
          ),
        'timer' || 'countdown' => const BoxConstraints(
            maxWidth: 170,
            maxHeight: 76,
          ),
        _ => const BoxConstraints(
            maxWidth: 168,
            maxHeight: 82,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final preview = item.preview;
    return Semantics(
      label: item.title,
      button: true,
      child: Tooltip(
        message: item.title,
        child: preview != null
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  item.onTap();
                },
                child: ConstrainedBox(
                  constraints: _constraints,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: IgnorePointer(child: preview),
                  ),
                ),
              )
            : _WidgetPill(item: item),
      ),
    );
  }
}

class _WidgetPill extends StatelessWidget {
  final _WidgetItem item;

  const _WidgetPill({required this.item});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        item.onTap();
      },
      child: LiquidGlassSurface(
        tier: GlassTier.light,
        borderRadius: StoryDesignTokens.radiusPill,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        useBlur: false,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(item.icon, size: 16, color: item.color),
            const SizedBox(width: 7),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StoryDesignTokens.uiStyle(
                12.5,
                color: StoryDesignTokens.inkInverse,
                weight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
