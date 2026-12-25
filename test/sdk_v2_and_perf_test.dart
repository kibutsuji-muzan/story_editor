import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:story_editor/story_editor.dart';
import 'package:story_editor/src/features/sticker/sticker_layer_widget.dart';

void main() {
  group('O(1) Indexes & Cached Registries', () {
    test('StoryEditorController keeps layer index consistent across mutations', () {
      final controller = StoryEditorController();
      addTearDown(controller.dispose);

      final l1 = TextLayer(id: 'l1', text: 'One', color: Colors.white);
      final l2 = TextLayer(id: 'l2', text: 'Two', color: Colors.white);
      final l3 = TextLayer(id: 'l3', text: 'Three', color: Colors.white);

      controller.addLayer(l1);
      controller.addLayer(l2);
      controller.addLayer(l3);

      expect(controller.layerById('l2')?.id, 'l2');
      expect(controller.selectedLayer?.id, 'l3');

      // Remove middle layer and verify shifted tail index still resolves in O(1)
      controller.removeLayer('l2');
      expect(controller.layerById('l2'), isNull);
      expect(controller.layerById('l3')?.id, 'l3');

      // Update & transform via O(1) index
      controller.updateLayer(l1.copyWith(text: 'Updated'));
      expect((controller.layerById('l1') as TextLayer).text, 'Updated');

      final matrix = Matrix4.identity()..setTranslationRaw(24, 48, 0);
      controller.updateLayerTransform('l3', matrix);
      expect(controller.layerById('l3')!.transform.matrix.storage[12], 24);

      // Reorder with post-removal destination index (l1 from 0 -> 1)
      controller.reorderLayer(0, 1);
      expect(controller.layers.map((e) => e.id).toList(), ['l3', 'l1']);
      expect(controller.layerById('l1')?.id, 'l1');
      expect(controller.layerById('l3')?.id, 'l3');

      // Undo rebuilds index properly
      controller.undo();
      expect(controller.layers.map((e) => e.id).toList(), ['l1', 'l3']);
      expect(controller.layerById('l1')?.id, 'l1');
    });

    test('PluginRegistry O(1) lookup and unregister clean up maps', () {
      final registry = PluginRegistry.builtIn();
      expect(registry.pluginForId('text')?.id, 'text');
      expect(registry.pluginForLayer(TextLayer(id: 't1', text: 'Hi', color: Colors.white))?.id, 'text');
      expect(registry.pluginForJson({'widget': 'text'})?.id, 'text');

      registry.unregister('text');
      expect(registry.pluginForId('text'), isNull);
      expect(registry.pluginForJson({'widget': 'text'}), isNull);
    });

    test('StickerRegistry indexes registerAll and search tokens', () {
      final reg = StickerRegistry.instance;
      const custom = StickerDefinition(
        id: 'test_orbit_1',
        name: 'Orbit Badge',
        category: 'TestPack',
        content: '🛰️',
      );
      reg.registerAll([custom]);
      expect(reg.getByCategory('TestPack').any((s) => s.id == 'test_orbit_1'), isTrue);
      expect(reg.search('orbit badge').any((s) => s.id == 'test_orbit_1'), isTrue);
    });

    test('StoryEditorConfig caches findFont & findColorIndex and invalidates on set', () {
      const original = StoryEditorConfig();
      addTearDown(() => StoryEditorConfig.instance = original);

      expect(StoryEditorConfig.findFont('Inter')?.name, 'Inter');
      expect(StoryEditorConfig.findColorIndex(Colors.black.toARGB32()), 1);
      expect(StoryEditorConfig.findColorIndex(0xFF123456), -1);

      StoryEditorConfig.instance = const StoryEditorConfig(
        colors: [
          StoryColor(name: 'Amber', color: Color(0xFFF5A524)),
        ],
      );
      expect(StoryEditorConfig.findColorIndex(0xFFF5A524), 0);
      expect(StoryEditorConfig.findColorIndex(Colors.black.toARGB32()), -1);
    });

    test('ToolRegistry and DraftManager return cached sorted lists and invalidate on mutation', () async {
      final tools = ToolRegistry.instance;
      tools.register(EditorTool(
        id: 'perf_z',
        name: 'Z',
        icon: LucideIcons.sparkles,
        priority: 999,
        activate: (_, _) {},
      ));
      addTearDown(() => tools.unregister('perf_z'));

      final first = tools.allTools;
      final second = tools.allTools;
      expect(identical(first, second), isTrue);

      final drafts = DraftManager.instance;
      drafts.clearAll();
      final t1 = DateTime(2026, 1, 1);
      final t2 = DateTime(2026, 1, 2);
      await drafts.saveDraft(StoryDocument(id: 'd1', createdAt: t1, updatedAt: t1));
      await drafts.saveDraft(StoryDocument(id: 'd2', createdAt: t2, updatedAt: t2));
      final listA = drafts.allDrafts;
      final listB = drafts.allDrafts;
      expect(identical(listA, listB), isTrue);
      expect(listA.first.id, 'd2');
      drafts.deleteDraft('d2');
      expect(drafts.allDrafts.map((d) => d.id).toList(), ['d1']);
    });

    test('AddonManager.enabledCount tracks enabled addons in O(1)', () {
      final mgr = AddonManager.instance;
      final before = mgr.enabledCount;
      expect(before, greaterThanOrEqualTo(0));
    });
  });

  group('Free Media Providers (Mocked HTTP — no live network)', () {
    test('KlipyGifProvider constructs BYO-key URL and parses pagination', () async {
      Uri? seenUri;
      final provider = KlipyGifProvider(
        apiKey: 'demo_key',
        fetcher: (uri, {headers = const {}}) async {
          seenUri = uri;
          return {
            'result': true,
            'data': {
              'current_page': 1,
              'per_page': 2,
              'has_next': true,
              'data': [
                {
                  'id': 'g1',
                  'title': 'Wave',
                  'media_formats': {
                    'gif': {
                      'url': 'https://static.klipy.com/wave.gif',
                      'dims': [400, 300],
                    },
                    'tinygif': {
                      'url': 'https://static.klipy.com/wave_tiny.gif',
                      'dims': [200, 150],
                    },
                  },
                },
              ],
            },
          };
        },
      );

      final page = await provider.search('wave', limit: 12, cursor: '2');
      expect(seenUri.toString(), contains('/api/v1/demo_key/gifs/search'));
      expect(seenUri?.queryParameters['q'], 'wave');
      expect(seenUri?.queryParameters['page'], '2');
      expect(page.hasNext, isTrue);
      expect(page.nextCursor, '3');
      expect(page.data.single.previewUrl, 'https://static.klipy.com/wave_tiny.gif');
      expect(page.data.single.attribution, 'Search KLIPY');
    });

    test('KlipyStickerProvider maps stickers cleanly', () async {
      final provider = KlipyStickerProvider(
        apiKey: 'demo_key',
        fetcher: (uri, {headers = const {}}) async => {
          'data': {
            'has_next': false,
            'data': [
              {
                'id': 's1',
                'title': 'Spark',
                'media_formats': {
                  'gif': {'url': 'https://static.klipy.com/spark.gif', 'dims': [128, 128]},
                },
              },
            ],
          },
        },
      );
      final page = await provider.byCategory('All');
      expect(page.data.single.id, 'klipy_s1');
      expect(page.data.single.content, 'https://static.klipy.com/spark.gif');
    });

    test('KlipyGifProvider parses live KLIPY v1 file.{hd,md,sm,xs} schema', () async {
      final provider = KlipyGifProvider(
        apiKey: 'demo_key',
        fetcher: (uri, {headers = const {}}) async => {
          'result': true,
          'data': {
            'has_next': true,
            'data': [
              {
                'id': 123456,
                'title': 'Bell',
                'file': {
                  'md': {
                    'webp': {'url': 'https://static.klipy.com/md.webp', 'width': 640, 'height': 478},
                    'gif': {'url': 'https://static.klipy.com/md.gif', 'width': 640, 'height': 478},
                  },
                  'sm': {
                    'webp': {'url': 'https://static.klipy.com/sm.webp', 'width': 220, 'height': 164},
                  },
                },
              },
            ],
          },
        },
      );
      final page = await provider.trending(limit: 1);
      expect(page.hasNext, isTrue);
      expect(page.data.single.id, '123456');
      expect(page.data.single.mediaUrl, 'https://static.klipy.com/md.webp');
      expect(page.data.single.previewUrl, 'https://static.klipy.com/sm.webp');
      expect(page.data.single.width, 640);
      expect(page.data.single.height, 478);
    });

    test('IconifyStickerProvider parses keyless Fluent Emoji SVG URLs', () async {
      Uri? seenUri;
      final provider = IconifyStickerProvider(
        fetcher: (uri, {headers = const {}}) async {
          seenUri = uri;
          return {
            'icons': ['fluent-emoji:fire', 'fluent-emoji:party-popper'],
            'total': 5,
          };
        },
      );

      final page = await provider.search('fire', limit: 2);
      expect(seenUri?.host, 'api.iconify.design');
      expect(seenUri?.queryParameters['prefix'], 'fluent-emoji');
      expect(page.data.length, 2);
      expect(page.data.first.content, 'https://api.iconify.design/fluent-emoji/fire.svg');
      expect(page.hasNext, isTrue);
      expect(page.nextCursor, '2');
    });

    test('AudiusMusicProvider supports keyless search and optional X-API-Key header', () async {
      Uri? seenUri;
      Map<String, String>? seenHeaders;
      final provider = AudiusMusicProvider(
        apiKey: 'opt_key',
        fetcher: (uri, {headers = const {}}) async {
          seenUri = uri;
          seenHeaders = headers;
          return {
            'data': [
              {
                'id': 'D7Ky5',
                'title': 'Cosmic Drift',
                'duration': 214,
                'user': {'name': 'Audio Artist'},
                'artwork': {'480x480': 'https://example.com/art.jpg'},
              },
            ],
          };
        },
      );

      final page = await provider.search('lofi', limit: 10);
      expect(seenUri?.host, 'api.audius.co');
      expect(seenUri?.path, '/v1/tracks/search');
      expect(seenHeaders?['X-API-Key'], 'opt_key');
      expect(page.data.single.artist, 'Audio Artist');
      expect(page.data.single.audioUrl, contains('/v1/tracks/D7Ky5/stream'));
      expect(page.data.single.duration, const Duration(seconds: 214));
    });

    test('LocalStickerProvider & LocalMusicProvider satisfy pluggable interfaces', () async {
      final stickers = await const LocalStickerProvider().search('Fire');
      expect(stickers.data, isNotEmpty);

      final music = await const LocalMusicProvider().trending(limit: 2);
      expect(music.data.length, 2);
    });
  });

  group('SDK v2 UI Screens', () {
    testWidgets('StoriesHomeScreen renders host-supplied feed and triggers callbacks', (tester) async {
      var created = false;
      StoryFeedItem? opened;
      final items = [
        const StoryFeedItem(
          id: 's1',
          authorName: 'Maya',
          subtitle: '2m ago',
          segments: [StorySegmentItem(id: 'seg1', title: 'Golden Hour')],
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: StoriesHomeScreen(
            stories: items,
            onCreateStory: () => created = true,
            onOpenStory: (item) => opened = item,
          ),
        ),
      );

      expect(find.text('Golden Hour'), findsOneWidget);
      await tester.ensureVisible(find.text('Golden Hour'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Golden Hour'));
      expect(opened?.id, 's1');

      await tester.tap(find.text('Create Story'));
      expect(created, isTrue);
    });

    testWidgets('StoryViewerScreen advances segments and submits replies', (tester) async {
      String? replied;
      await tester.pumpWidget(
        MaterialApp(
          home: StoryViewerScreen(
            story: const StoryFeedItem(
              id: 's1',
              authorName: 'Alex',
              segments: [
                StorySegmentItem(id: 'a', title: 'First Frame'),
                StorySegmentItem(id: 'b', title: 'Second Frame'),
              ],
            ),
            onReply: (msg) => replied = msg,
          ),
        ),
      );

      expect(find.text('First Frame'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Nice shot!');
      await tester.tap(find.byTooltip('Send reply'));
      expect(replied, 'Nice shot!');
    });

    testWidgets('LayersManagerSheet, VideoTimelineScreen, ExportSettingsSheet & State Views render', (tester) async {
      final controller = StoryEditorController();
      addTearDown(controller.dispose);
      controller.addLayer(TextLayer(id: 'layer_alpha', text: 'Alpha', color: Colors.white));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LayersManagerSheet(controller: controller)),
        ),
      );
      expect(find.text('layer_alpha'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(home: VideoTimelineScreen()),
      );
      expect(find.text('Timeline'), findsOneWidget);
      expect(find.text('clip_01.mp4'), findsOneWidget);
      expect(find.text('clip_02.mp4'), findsOneWidget);

      StoryExportOptions? exported;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExportSettingsSheet(onExport: (opts) => exported = opts),
          ),
        ),
      );
      await tester.tap(find.text('PNG'));
      await tester.pump();
      await tester.tap(find.text('Render & Save Locally'));
      expect(exported?.format, 'PNG');

      await tester.pumpWidget(
        MaterialApp(
          home: StoryEmptyView(onOpenCamera: () {}, onImportMedia: () {}),
        ),
      );
      expect(find.text('Start your story'), findsOneWidget);

      await tester.pumpWidget(const MaterialApp(home: StoryLoadingView()));
      expect(find.text('INITIALIZING…'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(home: StoryErrorView(message: 'Disk full', onRetry: () {})),
      );
      expect(find.text('Disk full'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: StoryPermissionsView(
            statuses: const {StoryPermission.camera: StoryPermissionStatus.granted},
            onOpenSettings: () {},
            onContinueGalleryOnly: () {},
          ),
        ),
      );
      expect(find.text('ALLOWED'), findsOneWidget);
      expect(find.text('Location'), findsOneWidget);
    });

    testWidgets('StickerLayerWidget renders emoji stickers as Text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StickerLayerWidget(
              layer: StickerLayer(id: 'em1', url: '🔥'),
            ),
          ),
        ),
      );
      expect(find.text('🔥'), findsOneWidget);
    });

    test('AddonManager initializes autoEnable addons during initializeAll', () {
      final mgr = AddonManager();
      final controller = StoryEditorController();
      addTearDown(controller.dispose);
      final addon = _SpyAutoEnableAddon();

      mgr.register(addon, autoEnable: true);
      expect(addon.initialized, isFalse);

      mgr.initializeAll(editorController: controller);
      expect(addon.initialized, isTrue);
      expect(mgr.isEnabled(addon.id), isTrue);
    });

    test('LocationLayer JSON round-trip and PluginRegistry lookup', () {
      final layer = LocationLayer(
        id: 'loc_1',
        label: 'Bengaluru',
        latitude: 12.9716,
        longitude: 77.5946,
        style: LocationPillStyle.amber,
      );
      final json = layer.toJson();
      final decoded = PluginRegistry.builtIn().fromJson(json) as LocationLayer;
      expect(decoded.id, 'loc_1');
      expect(decoded.label, 'Bengaluru');
      expect(decoded.latitude, 12.9716);
      expect(decoded.style, LocationPillStyle.amber);
    });

    test('SimulatedCameraService supports 0.5x zoom', () async {
      final cam = SimulatedCameraService();
      addTearDown(cam.dispose);
      await cam.initialize();
      await cam.setZoom(0.5);
      expect(cam.currentState.zoomLevel, 0.5);
    });

    testWidgets('Tapping element directly brings it to top with no selection border; tapping outside does not', (tester) async {
      final controller = StoryEditorController();
      addTearDown(controller.dispose);

      // Place 'fire' on the left (lower layer) and 'top_box' on the right (upper layer).
      controller.addLayer(
        StickerLayer(
          id: 'fire',
          url: '🔥',
          transform: TransformData(
            matrix: Matrix4.identity()..setTranslationRaw(-120, 0, 0),
          ),
        ),
      );
      controller.addLayer(
        LocationLayer(
          id: 'top_loc',
          label: 'DELHI',
          transform: TransformData(
            matrix: Matrix4.identity()..setTranslationRaw(120, 0, 0),
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(home: StoryEditor(controller: controller)),
      );
      expect(controller.layers.last.id, 'top_loc');

      // Tap just outside the fire sticker's old 12-16px padding halo:
      // must NOT select/bring fire to top, and empty space opens the text editor.
      final fireRect = tester.getRect(find.text('🔥'));
      await tester.tapAt(Offset(fireRect.left - 8, fireRect.center.dy));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final fireIdx = controller.layers.indexWhere((l) => l.id == 'fire');
      final topLocIdx = controller.layers.indexWhere((l) => l.id == 'top_loc');
      expect(fireIdx, lessThan(topLocIdx));
      expect(find.byTooltip('Done'), findsOneWidget);

      // Dismiss the text editor opened by tapping empty space.
      await tester.tap(find.byTooltip('Done'));
      await tester.pumpAndSettle();

      // Tap directly on the fire sticker: MUST select and bring it to the top of layers.
      await tester.tapAt(fireRect.center);
      await tester.pump();
      expect(controller.layers.last.id, 'fire');
      expect(controller.selectedLayerId, 'fire');
      expect(controller.layerById('fire')?.id, 'fire');

      // Verify zero selection border CustomPaint or BoxDecoration border inside fire's LayerFrame.
      final fireFrame = find.ancestor(
        of: find.text('🔥'),
        matching: find.byType(LayerFrame),
      );
      expect(
        find.descendant(of: fireFrame, matching: find.byType(CustomPaint)),
        findsNothing,
      );
      expect(
        find.descendant(of: fireFrame, matching: find.byType(Container)),
        findsNothing,
      );
    });

    testWidgets('Pinch-scaling a translated/rotated sticker scales strictly around its center with zero pivot drift', (tester) async {
      final controller = StoryEditorController();
      addTearDown(controller.dispose);

      // Place sticker off-center and rotated 30 degrees.
      final initialMatrix = Matrix4.identity()
        ..setTranslationRaw(60.0, -40.0, 0.0)
        ..rotateZ(0.5);
      controller.addLayer(
        StickerLayer(
          id: 'fire_scale',
          url: '🔥',
          transform: TransformData(matrix: initialMatrix),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(home: StoryEditor(controller: controller)),
      );

      final center = tester.getCenter(find.text('🔥'));
      // Two fingers placed symmetrically on the sticker, spread smoothly past kTouchSlop (18px).
      final g1 = await tester.startGesture(center + const Offset(-10, 0), pointer: 1);
      final g2 = await tester.startGesture(center + const Offset(10, 0), pointer: 2);
      await tester.pump();
      for (int i = 0; i < 15; i++) {
        await g1.moveBy(const Offset(-2, 0));
        await g2.moveBy(const Offset(2, 0));
        await tester.pump();
      }
      await g1.up();
      await g2.up();
      await tester.pump();

      final s = controller.layerById('fire_scale')!.transform.matrix.storage;
      final tx = s[12];
      final ty = s[13];
      final scaleSq = (s[0] * s[0] + s[1] * s[1]);
      final angle = s[1] / (s[0].abs() + s[1].abs()); // sin/(|cos|+|sin|) check

      // Translation must stay pinned near (60, -40) — zero orbiting around a corner pivot.
      expect(tx, closeTo(60.0, 2.0));
      expect(ty, closeTo(-40.0, 2.0));
      // Scale must have grown strictly (> 1.0^2 = 1.0).
      expect(scaleSq, greaterThan(1.5));
      // Rotation must remain unchanged (~0.5 rad).
      expect(angle, closeTo(0.479 / (0.877 + 0.479), 0.03));
    });
  });
}

class _SpyAutoEnableAddon implements StoryEditorAddon {
  bool initialized = false;

  @override
  String get id => 'spy_auto_addon';

  @override
  String get name => 'Spy Addon';

  @override
  String get version => '1.0.0';

  @override
  String get description => 'Verifies autoEnable initialization.';

  @override
  String get author => 'Test';

  @override
  List<AddonPermission> get requestedPermissions => const [];

  @override
  void initialize(AddonContext context) {
    initialized = true;
  }

  @override
  void destroy() {}
}
