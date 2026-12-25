import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';
import 'package:story_editor/src/features/text/text_editor_sheet.dart';

void main() {
  test('FilterPipeline applyWithIntensity interpolates matrix cleanly', () {
    final filter = FilterPipeline.instance.getFilter('clarendon')!;
    const child = SizedBox.shrink();

    // Zero intensity bypasses ColorFiltered
    expect(filter.applyWithIntensity(child, 0.0), same(child));

    // Half intensity blends toward identity
    final mid = filter.applyWithIntensity(child, 0.5) as ColorFiltered;
    expect(mid.colorFilter, isNotNull);

    // Full intensity applies matrix
    final full = filter.applyWithIntensity(child, 1.0) as ColorFiltered;
    expect(full.colorFilter, isNotNull);
  });

  test('TextLayer JSON round-trips fontSize, textAlign, and hasBackground', () {
    final original = TextLayer(
      id: 'txt_1',
      text: 'Golden Hour',
      fontSize: 52,
      textAlign: TextAlign.left,
      hasBackground: true,
    );
    final restored = TextLayer.fromJson(original.toJson());
    expect(restored.fontSize, 52);
    expect(restored.textAlign, TextAlign.left);
    expect(restored.hasBackground, isTrue);
  });

  testWidgets('Editor rail matches Penpot v3 collapsed/expanded layout and opens Widgets sheet', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(home: StoryEditor(controller: controller)),
    );

    // Undo and Redo are hidden initially; collapsed rail shows core actions + share bar.
    expect(find.byTooltip('Undo'), findsNothing);
    expect(find.byTooltip('Redo'), findsNothing);
    expect(find.byTooltip('Text'), findsOneWidget);
    expect(find.byTooltip('Widgets'), findsOneWidget);
    expect(find.byTooltip('Music'), findsNothing);
    expect(find.byTooltip('Draw'), findsOneWidget);
    expect(find.byTooltip('Filters & Effects'), findsOneWidget);
    expect(find.byTooltip('More tools'), findsOneWidget);
    expect(find.text('Your story'), findsNothing);
    expect(find.text('Close Friends'), findsNothing);
    expect(find.byTooltip('Preview & Export'), findsOneWidget);

    // Adding a layer reveals Undo and hides the bottom-left tap hint.
    controller.addLayer(TextLayer(id: 't1', text: 'Hi'));
    await tester.pump();
    expect(find.byTooltip('Undo'), findsOneWidget);

    // Record core icon position before expanding.
    final widgetsCenterBefore = tester.getCenter(find.byTooltip('Widgets'));

    // Expand vertical rail -> reveals Safe Zones, Layers, Timeline, Save (no developer-only Addons)
    await tester.tap(find.byTooltip('More tools'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final widgetsCenterMid = tester.getCenter(find.byTooltip('Widgets'));
    expect(widgetsCenterMid.dx, closeTo(widgetsCenterBefore.dx, 0.5));
    expect(widgetsCenterMid.dy, closeTo(widgetsCenterBefore.dy, 0.5));
    await tester.pumpAndSettle();
    final widgetsCenterAfter = tester.getCenter(find.byTooltip('Widgets'));
    expect(widgetsCenterAfter.dx, closeTo(widgetsCenterBefore.dx, 0.5));
    expect(widgetsCenterAfter.dy, closeTo(widgetsCenterBefore.dy, 0.5));
    expect(find.byTooltip('Safe Zones'), findsOneWidget);
    expect(find.byTooltip('Layers'), findsOneWidget);
    expect(find.byTooltip('Timeline'), findsOneWidget);
    expect(find.byTooltip('Addons'), findsNothing);

    await tester.tap(find.byTooltip('Safe Zones'));
    await tester.pumpAndSettle();
    expect(controller.isSafeZonesVisible, isTrue);

    // Open Widgets bottom sheet — contains end-user plugins, trays, and Stickers below.
    await tester.tap(find.byTooltip('Widgets'));
    await tester.pumpAndSettle();

    expect(find.text('Widgets & Plugins'), findsOneWidget);
    expect(find.byTooltip('MUSIC'), findsNothing);
    expect(find.byTooltip('IMAGE'), findsOneWidget);
    expect(find.byTooltip('LOCATION'), findsOneWidget);
    expect(find.text('ADDONS'), findsNothing);
    expect(find.text('CUSTOM ELEMENT'), findsNothing);

    final sheetScrollable = find.descendant(
      of: find.byType(AssetsBrowserSheet),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            w.axisDirection == AxisDirection.down &&
            w.physics is! NeverScrollableScrollPhysics,
      ),
    );
    await tester.dragUntilVisible(
      find.text('Recently used'),
      sheetScrollable,
      const Offset(0, -120),
      continuous: true,
    );
    expect(find.text('Recently used'), findsOneWidget);
    expect(find.text('GIFs'), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Stickers'),
      sheetScrollable,
      const Offset(0, -120),
      continuous: true,
    );
    expect(find.text('Stickers'), findsOneWidget);
  });

  testWidgets('AssetsBrowserSheet auto-lists newly registered plugins in both preview and pill modes', (tester) async {
    final prevConfig = StoryEditorConfig.instance;
    addTearDown(() => StoryEditorConfig.instance = prevConfig);

    final controller = StoryEditorController();
    final registry = PluginRegistry.builtIn()
      ..register(const MusicPlugin())
      ..register(const _DemoCustomPlugin());
    addTearDown(controller.dispose);

    // Default preview mode renders widget UI (with pill fallback for SizedBox.shrink custom plugins).
    StoryEditorConfig.instance = const StoryEditorConfig();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssetsBrowserSheet(
            controller: controller,
            pluginRegistry: registry,
          ),
        ),
      ),
    );
    expect(find.byTooltip('MUSIC'), findsOneWidget);
    expect(find.text('MY PLUGIN'), findsOneWidget);

    // Host can switch to compact icon + label pills.
    StoryEditorConfig.instance = const StoryEditorConfig(
      widgetDisplayStyle: WidgetDisplayStyle.labelWithIcon,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: const ValueKey('pill_mode'),
          body: AssetsBrowserSheet(
            controller: controller,
            pluginRegistry: registry,
          ),
        ),
      ),
    );
    expect(find.text('MUSIC'), findsOneWidget);
    expect(find.text('MY PLUGIN'), findsOneWidget);
  });

  testWidgets('FiltersEffectsSheet updates filter and intensity', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: FiltersEffectsSheet(controller: controller)),
      ),
    );

    await tester.tap(find.text('Clarendon'));
    await tester.pumpAndSettle();
    expect(controller.activeFilterId, 'clarendon');

    controller.setFilterIntensity(0.5);
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);
  });

  testWidgets('AssetsBrowserSheet search page filters emojis and returns home', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AssetsBrowserSheet(controller: controller)),
      ),
    );

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'fire');
    await tester.pump();
    expect(find.text('🔥'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Widgets & Plugins'), findsOneWidget);
  });

  testWidgets('Recently used sub-page shows emojis, stickers, and GIFs with back navigation', (tester) async {
    final store = RecentMediaStore.instance;
    store.clear();
    addTearDown(store.clear);

    final controller = StoryEditorController();
    const gifProvider = _FakeGifProvider();
    const stickerProvider = _FakeStickerProvider();
    MediaProviderRegistry.instance.registerGifProvider(gifProvider);
    MediaProviderRegistry.instance.registerStickerProvider(stickerProvider);
    addTearDown(() {
      MediaProviderRegistry.instance.unregisterGifProvider(gifProvider.id);
      MediaProviderRegistry.instance.unregisterStickerProvider(stickerProvider.id);
      controller.dispose();
    });

    store.recordSticker(
      const StickerDefinition(id: 'e1', name: 'Fire', category: 'Reactions', content: '🔥'),
    );
    store.recordGif(
      const RemoteGif(
        id: 'g9',
        title: 'Wave',
        previewUrl: 'https://example.invalid/wave.gif',
        mediaUrl: 'https://example.invalid/wave.gif',
      ),
    );
    // Re-recording deduplicates and moves to index 0.
    store.recordSticker(
      const StickerDefinition(id: 'e1', name: 'Fire', category: 'Reactions', content: '🔥'),
    );
    expect(store.items.length, 2);
    expect(store.items.first.kind, RecentMediaKind.emoji);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AssetsBrowserSheet(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    final sheetScrollable = find.descendant(
      of: find.byType(AssetsBrowserSheet),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            w.axisDirection == AxisDirection.down &&
            w.physics is! NeverScrollableScrollPhysics,
      ),
    );

    // Open Recently used sub-page.
    await tester.dragUntilVisible(
      find.text('Recently used'),
      sheetScrollable,
      const Offset(0, -120),
      continuous: true,
    );
    await tester.ensureVisible(find.text('Recently used'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recently used'));
    await tester.pumpAndSettle();
    expect(find.text('Clear'), findsOneWidget);
    expect(find.text('🔥'), findsOneWidget);

    // Back returns to Widgets home.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Widgets & Plugins'), findsOneWidget);

    // Search sub-page mixes GIFs & stickers with horizontal emoji strip.
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.text('Load more'), findsOneWidget);
    expect(find.text('🔥'), findsWidgets);

    // Back returns to home -> open GIFs folder sub-page -> Back -> open Trending folder sub-page.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('GIFs'),
      sheetScrollable,
      const Offset(0, -120),
      continuous: true,
    );
    await tester.ensureVisible(find.text('GIFs').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('GIFs').first);
    await tester.pumpAndSettle();
    expect(find.text('Load more GIFs'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Trending'),
      sheetScrollable,
      const Offset(0, -120),
      continuous: true,
    );
    await tester.ensureVisible(find.text('Trending'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trending'));
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.text('😎'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Widgets & Plugins'), findsOneWidget);
  });

  testWidgets('TextEditorSheet updates alignment and background toggle', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(home: TextEditorSheet(controller: controller)),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Text alignment'));
    await tester.pump();
    await tester.tap(find.text('A'));
    await tester.pump();

    expect(controller.layers.single, isA<TextLayer>());
    final layer = controller.layers.single as TextLayer;
    expect(layer.hasBackground, isTrue);
    expect(find.text('SIZE'), findsOneWidget);
  });

  test('StoryEditorController.cycleEffect wraps forward and backward', () {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);
    final effects = EffectsEngine.instance.allEffects;
    expect(effects.length, greaterThan(2));

    // Swipe next from none -> effects[1]
    final next = controller.cycleEffect(1);
    expect(next?.id, effects[1].id);
    expect(controller.activeEffectId, effects[1].id);

    // Swipe back -> none (null)
    final prev = controller.cycleEffect(-1);
    expect(prev?.id, 'none');
    expect(controller.activeEffectId, isNull);

    // Wrap backward from none -> last effect
    final wrapped = controller.cycleEffect(-1);
    expect(wrapped?.id, effects.last.id);
    expect(controller.activeEffectId, effects.last.id);
  });

  testWidgets('DrawingCanvasOverlay removes bottom sheet and supports closing brush bar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DrawingCanvasOverlay(
          onDone: (_) {},
          onCancel: () {},
        ),
      ),
    );

    expect(find.byType(StoryModalSheet), findsNothing);
    expect(find.text('Pen'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);

    await tester.tap(find.byTooltip('Close brush bar'));
    await tester.pumpAndSettle();
    expect(find.text('Brushes'), findsOneWidget);
    expect(find.text('Pen'), findsNothing);

    await tester.tap(find.text('Brushes'));
    await tester.pumpAndSettle();
    expect(find.text('Pen'), findsOneWidget);
  });

  testWidgets('StoryEditor hides behind-layer chrome while overlay is active', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);
    controller.addLayer(TextLayer(id: 'hero_txt', text: 'Solo'));

    await tester.pumpWidget(
      MaterialApp(home: StoryEditor(controller: controller)),
    );

    controller.setOverlayActive(true, editingLayerId: 'hero_txt');
    await tester.pumpAndSettle();

    final hiddenLayer = find.byKey(const ValueKey('hero_txt_hidden'));
    expect(hiddenLayer, findsOneWidget);
    final opacity = tester.widget<Opacity>(
      find.descendant(of: hiddenLayer, matching: find.byType(Opacity)).first,
    );
    expect(opacity.opacity, 0.0);
  });

  testWidgets('MusicTrimOverlay confirms startMs and clip duration', (tester) async {
    int? gotStart;
    int? gotDuration;
    const track = MusicTrack(
      id: 'trk_1',
      title: 'Echoes',
      artist: 'HME',
      audioUrl: '',
      albumArt: '',
      duration: Duration(seconds: 90),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MusicTrimOverlay(
          track: track,
          onCancel: () {},
          onConfirm: (startMs, durationMs) {
            gotStart = startMs;
            gotDuration = durationMs;
          },
        ),
      ),
    );

    expect(find.text('Music only'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);

    await tester.tap(find.text('30'));
    await tester.pump();
    expect(find.text('15'), findsOneWidget);

    // Color wheel chip cycles card tint cleanly.
    await tester.tap(find.byTooltip('Card tint'));
    await tester.pump();

    await tester.tap(find.byTooltip('Done'));
    await tester.pump();
    expect(gotStart, isNotNull);
    expect(gotDuration, 15000);
  });

  testWidgets('StoryCanvas renders gradient:// template backgrounds', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);
    controller.loadDocument(TemplateRegistry.instance.allTemplates.first.createDocument());

    await tester.pumpWidget(
      MaterialApp(home: StoryEditor(controller: controller)),
    );

    final bg = controller.state.background;
    expect(bg, isA<NetworkMediaSource>());
    expect((bg as NetworkMediaSource).url.startsWith('gradient://'), isTrue);
    expect(find.byType(DecoratedBox), findsWidgets);
  });

  testWidgets('Horizontal swipe on StoryCanvas cycles filters & effects in order', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(home: StoryEditor(controller: controller)),
    );

    final secondLook = controller.swipeLooks[1];
    final center = tester.getCenter(find.byType(StoryCanvas));

    // Swipe right-to-left -> advances to next filter/effect (shows live wipe badge above seam).
    final g1 = await tester.startGesture(center + const Offset(80, 0));
    await g1.moveBy(const Offset(-30, 0));
    await tester.pump();
    expect(find.text(secondLook.name), findsOneWidget);
    await g1.moveBy(const Offset(-90, 0));
    await g1.up();
    await tester.pump();
    expect(controller.currentSwipeLookIndex, 1);

    // Swipe left-to-right -> returns to Original.
    await tester.drag(find.byType(StoryCanvas), const Offset(120, 0));
    await tester.pump();
    expect(controller.currentSwipeLookIndex, 0);
    expect(controller.activeFilterId, isNull);
    expect(controller.activeEffectId, isNull);
  });

  testWidgets('AssetsBrowserSheet loads remote GIFs and Online Stickers when providers are registered', (tester) async {
    final controller = StoryEditorController();
    const gifProvider = _FakeGifProvider();
    const stickerProvider = _FakeStickerProvider();
    MediaProviderRegistry.instance.registerGifProvider(gifProvider);
    MediaProviderRegistry.instance.registerStickerProvider(stickerProvider);
    addTearDown(() {
      MediaProviderRegistry.instance.unregisterGifProvider(gifProvider.id);
      MediaProviderRegistry.instance.unregisterStickerProvider(stickerProvider.id);
      controller.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AssetsBrowserSheet(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: find.byType(AssetsBrowserSheet),
      matching: find.byType(Scrollable),
    ).first;

    await tester.scrollUntilVisible(find.text('GIFs'), 200, scrollable: scrollable);
    await tester.scrollUntilVisible(find.text('Load more GIFs'), 200, scrollable: scrollable);
    expect(find.text('Load more GIFs'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Online Stickers'), 200, scrollable: scrollable);
    expect(find.text('Online Stickers'), findsOneWidget);
    expect(find.text('😎'), findsOneWidget);
  });

  testWidgets('Default font resolves to bundled Inter unless host app sets a custom font', (tester) async {
    final prevConfig = StoryEditorConfig.instance;
    addTearDown(() => StoryEditorConfig.instance = prevConfig);

    final controller = StoryEditorController();
    addTearDown(controller.dispose);

    // 1. Default theme (no custom font) -> bundled Inter, no bottom help text.
    StoryEditorConfig.instance = const StoryEditorConfig();
    await tester.pumpWidget(MaterialApp(home: StoryEditor(controller: controller)));
    expect(StoryDesignTokens.resolvedFontFamily, 'Inter');
    expect(StoryDesignTokens.resolvedFontPackage, 'story_editor');
    expect(find.text('Tap canvas for text…'), findsNothing);

    // 2. Host app custom ThemeData font -> honors host font without package prefix.
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(
          textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'CustomAppFont'),
        ),
        home: StoryEditor(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(StoryDesignTokens.resolvedFontFamily, 'CustomAppFont');
    expect(StoryDesignTokens.resolvedFontPackage, isNull);

    // 3. Explicit StoryEditorConfig.defaultFontFamily takes precedence.
    StoryEditorConfig.instance = const StoryEditorConfig(defaultFontFamily: 'ConfigFont');
    await tester.pumpWidget(MaterialApp(home: StoryEditor(controller: controller)));
    await tester.pumpAndSettle();
    expect(StoryDesignTokens.resolvedFontFamily, 'ConfigFont');
    expect(StoryDesignTokens.resolvedFontPackage, isNull);
  });
}

class _FakeGifProvider implements GifProvider {
  const _FakeGifProvider();

  @override
  String get id => 'fake_gifs';

  @override
  String get displayName => 'Fake GIFs';

  @override
  Future<MediaPage<RemoteGif>> trending({int limit = 24, String? cursor}) async {
    return const MediaPage(
      data: [
        RemoteGif(
          id: 'g1',
          title: 'Wave',
          previewUrl: 'https://example.invalid/wave.gif',
          mediaUrl: 'https://example.invalid/wave.gif',
        ),
      ],
      nextCursor: '2',
      hasNext: true,
    );
  }

  @override
  Future<MediaPage<RemoteGif>> search(String query, {int limit = 24, String? cursor}) =>
      trending(limit: limit, cursor: cursor);
}

class _FakeStickerProvider implements StickerProvider {
  const _FakeStickerProvider();

  @override
  String get id => 'fake_stickers';

  @override
  String get displayName => 'Fake Stickers';

  @override
  Future<MediaPage<StickerDefinition>> byCategory(String category, {int limit = 30, String? cursor}) async {
    return const MediaPage(
      data: [
        StickerDefinition(
          id: 's1',
          name: 'Cool',
          category: 'Emoji',
          content: '😎',
        ),
      ],
    );
  }

  @override
  Future<MediaPage<StickerDefinition>> search(String query, {int limit = 30, String? cursor}) =>
      byCategory(query, limit: limit, cursor: cursor);
}

class _DemoCustomPlugin extends EditorPlugin {
  const _DemoCustomPlugin()
      : super(id: 'demo_custom', name: 'My Plugin', icon: Icons.star);

  @override
  Set<LayerType> get supportedLayerTypes => const {};

  @override
  Set<String> get supportedWidgetTypes => const {};

  @override
  EditorLayer createLayer() => TextLayer(id: 'demo', text: 'Demo');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) => const SizedBox.shrink();

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => layer.toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) => TextLayer.fromJson(json);

  @override
  Future<void> onTap(BuildContext context, StoryEditorController controller) async {}
}
