import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:story_editor/story_editor.dart';

class _CustomBadgePlugin extends EditorPlugin with InteractiveStoryPluginMixin, PluginMetadataMixin {
  const _CustomBadgePlugin()
      : super(id: 'badge_plugin', name: 'Badge', icon: LucideIcons.badgeCheck);

  @override
  String get version => '1.2.0';
  @override
  String get description => 'Interactive custom badge widget';
  @override
  String get layerTypeKey => 'custom_badge';
  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.custom};
  @override
  Set<String> get supportedWidgetTypes => const {'custom_badge'};

  @override
  EditorLayer createLayer() => CustomStoryLayer(
        id: 'b_1',
        customType: 'custom_badge',
        element: const StoryElement(id: 'b_1', type: 'custom_badge'),
      );

  @override
  String timelineLabel(EditorLayer layer) => 'VIP Badge';

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) => const Text('Badge Static');

  @override
  Widget? buildSettingsSheet(BuildContext context, EditorLayer layer) {
    return const SizedBox(height: 120, child: Center(child: Text('Badge Settings Sheet')));
  }

  @override
  Widget? buildInteractiveLayer(
    BuildContext context,
    EditorLayer layer,
    StoryInteractionContext interaction,
  ) {
    return ElevatedButton(
      onPressed: () {
        interaction.emit(layer.id, 'custom_badge', {'clicked': true});
        interaction.burstEmoji('✨');
      },
      child: const Text('Tap Badge'),
    );
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => layer.toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) => CustomStoryLayer.fromJson(json);
}

class _CustomCouponPlugin extends EditorPlugin {
  const _CustomCouponPlugin()
      : super(id: 'coupon_plugin', name: 'Coupon', icon: LucideIcons.ticket);

  @override
  String get layerTypeKey => 'custom_coupon';
  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.custom};
  @override
  Set<String> get supportedWidgetTypes => const {'custom_coupon'};

  @override
  EditorLayer createLayer() => CustomStoryLayer(
        id: 'c_1',
        customType: 'custom_coupon',
        element: const StoryElement(id: 'c_1', type: 'custom_coupon'),
      );

  @override
  String timelineLabel(EditorLayer layer) => 'Coupon 20%';

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) => const Text('SAVE20');

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => layer.toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) => CustomStoryLayer.fromJson(json);
}

class _SlotTestAddon extends StoryEditorAddon {
  @override
  String get id => 'slot_test_addon';
  @override
  String get name => 'Slot Test';
  @override
  String get version => '1.0.0';
  @override
  String get description => 'Verifies AddonContext.ui wiring';

  @override
  void initialize(AddonContext context) {
    context.ui.registerSlotWidget('test-slot', const Text('AddonBtn'));
    context.ui.showToast('Ready');
  }

  @override
  void destroy() {
    UISlotSystem.instance.unregisterAll('test-slot');
  }
}

void main() {
  test('Two custom plugins sharing LayerType.custom coexist without collisions', () {
    final registry = PluginRegistry.builtIn()
      ..register(const _CustomBadgePlugin())
      ..register(const _CustomCouponPlugin());

    final badge = const _CustomBadgePlugin().createLayer();
    final coupon = const _CustomCouponPlugin().createLayer();

    expect(registry.pluginForLayer(badge)?.id, 'badge_plugin');
    expect(registry.pluginForLayer(coupon)?.id, 'coupon_plugin');
    expect(registry.timelineLabel(badge), 'VIP Badge');
    expect(registry.timelineLabel(coupon), 'Coupon 20%');

    final badgeRound = registry.fromJson(registry.toJson(badge)) as CustomStoryLayer;
    final couponRound = registry.fromJson(registry.toJson(coupon)) as CustomStoryLayer;
    expect(badgeRound.customType, 'custom_badge');
    expect(couponRound.customType, 'custom_coupon');

    // TimelineEngine uses custom plugin timelineLabel via scoped registry.
    final controller = StoryEditorController(
      initialState: EditorState(layers: [badge, coupon]),
    );
    addTearDown(controller.dispose);
    final engine = TimelineEngine.fromEditor(
      controller: controller,
      pluginRegistry: registry,
    );
    expect(engine.rows.map((r) => r.label), containsAll(['VIP Badge', 'Coupon 20%']));
  });

  testWidgets('Scoped pluginRegistry enables interactive third-party plugin inside StoryViewerScreen', (tester) async {
    final registry = PluginRegistry.builtIn()..register(const _CustomBadgePlugin());
    final events = <StoryWidgetInteraction>[];
    final story = StoryFeedItem(
      id: 's_custom',
      authorName: 'Dev',
      segments: [
        StorySegmentItem(
          id: 'seg_1',
          layers: [const _CustomBadgePlugin().createLayer()],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(
          extensions: const [StoryThemeData(primaryAccent: Colors.teal)],
        ),
        home: StoryViewerScreen(
          story: story,
          pluginRegistry: registry,
          onWidgetInteraction: events.add,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Tap Badge'), findsOneWidget);
    await tester.tap(find.text('Tap Badge'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));

    expect(events.single.widgetType, 'custom_badge');
    expect(events.single.payload['clicked'], isTrue);
    expect(find.text('✨').evaluate().length, greaterThan(0));

    // Confirm StoryThemeData extension resolves cleanly.
    final resolvedTheme = StoryThemeData.of(tester.element(find.text('Tap Badge')));
    expect(resolvedTheme.primaryAccent, Colors.teal);

    await tester.pump(const Duration(seconds: 3));
  });

  test('MediaApiKeys configures KLIPY and GIPHY providers and parses GIPHY response', () {
    final reg = MediaProviderRegistry();
    reg.configureApiKeys(const MediaApiKeys(
      klipyApiKey: 'test_klipy',
      giphyApiKey: 'test_giphy',
      customKeys: {'my_provider': 'abc123'},
    ));
    expect(reg.gifProviders.map((p) => p.id), containsAll(['klipy_gifs', 'giphy_gifs']));
    expect(reg.stickerProviders.map((p) => p.id), contains('klipy_stickers'));

    final page = GiphyGifProvider.parseResponse({
      'data': [
        {
          'id': 'g1',
          'title': 'Wave',
          'images': {
            'original': {'url': 'https://media.giphy.com/g1.gif', 'width': '300', 'height': '200'},
            'fixed_width_small': {'url': 'https://media.giphy.com/g1_sm.gif'},
          },
        },
      ],
      'pagination': {'total_count': 10},
    }, offset: 0, limit: 1);
    expect(page.data.single.id, 'g1');
    expect(page.data.single.previewUrl, 'https://media.giphy.com/g1_sm.gif');
    expect(page.hasNext, isTrue);
    expect(page.nextCursor, '1');
  });

  test('AddonManager wires AddonContext.ui to UISlotSystem and toast callback', () {
    String? toastMsg;
    final controller = StoryEditorController();
    final addon = _SlotTestAddon();
    addTearDown(() {
      AddonManager.instance.unregister(addon.id);
      controller.dispose();
    });

    AddonManager.instance.register(addon);
    AddonManager.instance.enable(
      addon.id,
      editorController: controller,
      onShowToast: (m) => toastMsg = m,
    );
    expect(UISlotSystem.instance.hasWidgets('test-slot'), isTrue);
    expect(toastMsg, 'Ready');
  });

  testWidgets('StoryEditorConfigScope isolates sibling configs', (tester) async {
    const configA = StoryEditorConfig(maxLayersCount: 3);
    const configB = StoryEditorConfig(maxLayersCount: 42);
    int? seenA;
    int? seenB;

    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            StoryEditorConfigScope(
              config: configA,
              child: Builder(builder: (ctx) {
                seenA = StoryEditorConfig.of(ctx).maxLayersCount;
                return const SizedBox();
              }),
            ),
            StoryEditorConfigScope(
              config: configB,
              child: Builder(builder: (ctx) {
                seenB = StoryEditorConfig.of(ctx).maxLayersCount;
                return const SizedBox();
              }),
            ),
          ],
        ),
      ),
    );
    expect(seenA, 3);
    expect(seenB, 42);
  });

  testWidgets('StoryEditor wires railBuilder, bottomActionBuilder, and layerWrapperBuilder', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);
    controller.addLayer(const _CustomBadgePlugin().createLayer());
    final registry = PluginRegistry(plugins: const [_CustomBadgePlugin()]);

    await tester.pumpWidget(
      MaterialApp(
        home: StoryEditor(
          controller: controller,
          pluginRegistry: registry,
          config: StoryEditorConfig(
            builders: StoryEditorBuilders(
              railBuilder: (_, _, _, _) => const Text('CUSTOM_RAIL'),
              bottomActionBuilder: (_, _, _) => const Text('CUSTOM_CTA'),
              layerWrapperBuilder: (_, layer, child) =>
                  Column(mainAxisSize: MainAxisSize.min, children: [const Text('WRAPPED'), child]),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('CUSTOM_RAIL'), findsOneWidget);
    expect(find.text('CUSTOM_CTA'), findsOneWidget);
    expect(find.text('WRAPPED'), findsOneWidget);
  });

  testWidgets('StoryPreviewScreen invokes StoryExporter and ownerInsightsBuilder', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);
    final exporter = _FakeExporter();

    await tester.pumpWidget(
      MaterialApp(
        home: StoryPreviewScreen(
          controller: controller,
          animateProgress: false,
          initialMode: StoryViewMode.owner,
          exporter: exporter,
          builders: StoryEditorBuilders(
            ownerInsightsBuilder: (_, _) => const SizedBox(
              height: 120,
              child: Center(child: Text('CUSTOM_INSIGHTS')),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Tap Owner insights dock pill (0 views) -> custom builder appears
    await tester.tap(find.text('0'));
    await tester.pumpAndSettle();
    expect(find.text('CUSTOM_INSIGHTS'), findsOneWidget);
    Navigator.of(tester.element(find.text('CUSTOM_INSIGHTS'))).pop();
    await tester.pumpAndSettle();

    // Tap Save button -> custom exporter runs
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    expect(exporter.called, isTrue);
    expect(find.textContaining('/tmp/fake.mp4'), findsOneWidget);
  });

  testWidgets('LayersManagerSheet opens plugin buildSettingsSheet', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);
    final plugin = const _CustomBadgePlugin();
    controller.addLayer(plugin.createLayer());
    final registry = PluginRegistry(plugins: [plugin]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayersManagerSheet(
            controller: controller,
            pluginRegistry: registry,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Settings'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Badge Settings Sheet'), findsOneWidget);
  });

  testWidgets('StoryThemeData visibly overrides LiquidGlassSurface and StoryStickerCard', (tester) async {
    const customAccent = Color(0xFFFF3366);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(
          extensions: const [
            StoryThemeData(primaryAccent: customAccent),
          ],
        ),
        home: const Scaffold(
          body: Column(
            children: [
              LiquidGlassSurface(
                tier: GlassTier.azure,
                child: Text('BTN'),
              ),
              StoryStickerCard(
                theme: StoryWidgetTheme.accent,
                child: Text('CARD'),
              ),
            ],
          ),
        ),
      ),
    );
    final containers = tester.widgetList<Container>(find.byType(Container));
    final colors = containers
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.color)
        .whereType<Color>()
        .toList();
    expect(colors.any((c) => c == customAccent), isTrue);
    expect(colors.any((c) => c == customAccent.withValues(alpha: 0.95)), isTrue);
  });

  test('CompositedStoryExporter exports project JSON and video composition plan', () async {
    final tmp = await Directory.systemTemp.createTemp('story_exp_test_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });
    final controller = StoryEditorController();
    addTearDown(controller.dispose);
    controller.addLayer(const _CustomBadgePlugin().createLayer());
    final registry = PluginRegistry(plugins: const [_CustomBadgePlugin()]);

    final exporter = CompositedStoryExporter(
      outputDirectory: tmp,
      pluginRegistry: registry,
    );

    final projectRes = await exporter.exportStory(
      controller: controller,
      options: const StoryExportOptions(exportAsProjectOnly: true),
    );
    expect(projectRes.success, isTrue);
    expect(File(projectRes.outputPath!).existsSync(), isTrue);

    final mp4NoEncoder = await exporter.exportStory(
      controller: controller,
      options: const StoryExportOptions(format: 'MP4'),
      filterId: 'mono',
    );
    expect(mp4NoEncoder.success, isFalse);
    expect(mp4NoEncoder.errorMessage, contains('.composition.json'));

    ExportCompositionPlan? capturedPlan;
    final withEncoder = CompositedStoryExporter(
      outputDirectory: tmp,
      pluginRegistry: registry,
      videoEncoder: (plan, _) async {
        capturedPlan = plan;
        return StoryExportResult.ok(outputPath: '${tmp.path}/out.mp4');
      },
    );
    final mp4Res = await withEncoder.exportStory(
      controller: controller,
      options: const StoryExportOptions(format: 'MP4'),
      filterId: 'warm',
    );
    expect(mp4Res.success, isTrue);
    expect(capturedPlan?.filterId, 'warm');
    expect(capturedPlan?.layerCount, 1);
  });

  test('AddonManager enforces requestedPermissions at runtime', () {
    final controller = StoryEditorController();
    final addon = _RestrictedAddon();
    addTearDown(() {
      AddonManager.instance.unregister(addon.id);
      controller.dispose();
    });

    AddonManager.instance.register(addon);
    AddonManager.instance.enable(addon.id, editorController: controller);
    expect(AddonManager.instance.isEnabled(addon.id), isFalse);
    expect(
      AddonManager.instance.getError(addon.id),
      contains('AddonPermissionDeniedException'),
    );
  });

  testWidgets('AssetsBrowserSheet renders ToolRegistry tools and fires activate', (tester) async {
    final controller = StoryEditorController();
    addTearDown(controller.dispose);
    bool activated = false;
    final tool = EditorTool(
      id: 'test_tool_pill',
      name: 'Magic',
      icon: LucideIcons.wandSparkles,
      activate: (_, _) => activated = true,
    );
    ToolRegistry.instance.register(tool);
    addTearDown(() => ToolRegistry.instance.unregister(tool.id));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssetsBrowserSheet(controller: controller),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('MAGIC'), findsOneWidget);
    await tester.tap(find.text('MAGIC'));
    await tester.pump();
    expect(activated, isTrue);
  });

  testWidgets('StoryLoadingView and StoryErrorView honor StoryEditorBuilders', (tester) async {
    final config = StoryEditorConfig(
      builders: StoryEditorBuilders(
        loadingBuilder: (_, label) => Text('LOADING:$label'),
        errorBuilder: (_, err, retry) => Text('ERROR:$err'),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: StoryEditorConfigScope(
          config: config,
          child: Column(
            children: [
              const StoryLoadingView(statusLabel: 'WAIT'),
              StoryErrorView(message: 'boom', code: 'E42', onRetry: () {}),
            ],
          ),
        ),
      ),
    );
    expect(find.text('LOADING:WAIT'), findsOneWidget);
    expect(find.text('ERROR:E42'), findsOneWidget);
  });
}

class _RestrictedAddon extends StoryEditorAddon {
  @override
  String get id => 'restricted_addon';
  @override
  String get name => 'Restricted';
  @override
  String get version => '1.0.0';
  @override
  String get description => 'Declares no permissions';
  @override
  List<AddonPermission> get requestedPermissions => const [];

  @override
  void initialize(AddonContext context) {
    context.ui.showToast('Should be blocked');
  }

  @override
  void destroy() {}
}

class _FakeExporter implements StoryExporter {
  bool called = false;

  @override
  Future<StoryExportResult> exportStory({
    required StoryEditorController controller,
    required StoryExportOptions options,
    String? filterId,
    String? effectId,
    void Function(double progress)? onProgress,
  }) async {
    called = true;
    return const StoryExportResult.ok(outputPath: '/tmp/fake.mp4');
  }
}
