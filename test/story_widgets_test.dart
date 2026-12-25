import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

class _FakeGallery implements GalleryService {
  final List<MediaAsset> items;
  _FakeGallery(this.items);

  @override
  Future<List<MediaAsset>> getRecentMedia({int limit = 50}) async =>
      items.take(limit).toList();

  @override
  Future<MediaAsset?> pickMedia() async => items.isNotEmpty ? items.first : null;
}

void main() {
  group('TimerLayer algorithm', () {
    test('parseDuration handles DD:HH:MM:SS, HH:MM:SS, MM:SS, bare seconds, and rejects invalid', () {
      expect(TimerLayer.parseDuration('1:02:03:04'), const Duration(days: 1, hours: 2, minutes: 3, seconds: 4));
      expect(TimerLayer.parseDuration('01:02:03'), const Duration(hours: 1, minutes: 2, seconds: 3));
      expect(TimerLayer.parseDuration('05:30'), const Duration(minutes: 5, seconds: 30));
      expect(TimerLayer.parseDuration('90'), const Duration(seconds: 90));
      expect(TimerLayer.parseDuration('-15'), Duration.zero);
      expect(TimerLayer.parseDuration('abc'), Duration.zero);
      expect(TimerLayer.parseDuration(''), Duration.zero);
    });

    test('remainingAt uses ceiling rounding and clamps at zero', () {
      final start = DateTime.utc(2026, 12, 25, 12, 0, 0);
      final layer = TimerLayer(
        id: 't1',
        durationSeconds: 10,
        createdAt: start.toIso8601String(),
      );
      expect(layer.remainingAt(start.add(const Duration(milliseconds: 100))), const Duration(seconds: 10));
      expect(layer.remainingAt(start.add(const Duration(milliseconds: 1000))), const Duration(seconds: 9));
      expect(layer.remainingAt(start.add(const Duration(seconds: 12))), Duration.zero);
      expect(layer.progressAt(start.add(const Duration(seconds: 5))), closeTo(0.5, 0.01));
    });

    test('JSON round-trips both modern and legacy timer payloads', () {
      final layer = TimerLayer(id: 't2', durationSeconds: 125, label: 'Break', style: StoryWidgetTheme.accent);
      final restored = TimerLayer.fromJson(layer.toJson());
      expect(restored.durationSeconds, 125);
      expect(restored.label, 'Break');
      expect(restored.style, StoryWidgetTheme.accent);

      final legacy = TimerLayer.fromJson({
        'widget': 'timer',
        'key': 'legacy_1',
        'duration': '00:02:30',
        'createdAt': DateTime.utc(2026, 12, 25, 10).toIso8601String(),
      });
      expect(legacy.durationSeconds, 150);
    });
  });

  group('New story widgets models & JSON', () {
    test('LinkLayer normalizes safe URLs and rejects unsafe schemes', () {
      expect(LinkLayer.normalizeUrl('example.com/path'), 'https://example.com/path');
      expect(LinkLayer.normalizeUrl('http://sub.domain.org'), 'http://sub.domain.org');
      expect(LinkLayer.normalizeUrl('javascript:alert(1)'), isNull);
      expect(LinkLayer.normalizeUrl('not a url'), isNull);

      final layer = LinkLayer(id: 'l1', url: 'https://www.example.com', style: StoryWidgetTheme.dark);
      expect(layer.displayLabel, 'example.com');
      final restored = PluginRegistry.instance.fromJson(layer.toJson()) as LinkLayer;
      expect(restored.url, 'https://www.example.com');
      expect(restored.style, StoryWidgetTheme.dark);
    });

    test('DateTimeLayer, QuestionLayer, EmojiSliderLayer, and CountdownLayer round-trip via PluginRegistry', () {
      final registry = PluginRegistry.instance;

      final dt = DateTimeLayer(id: 'd1', format: DateTimeStampFormat.calendarCard, isLive: false);
      final dtBack = registry.fromJson(dt.toJson()) as DateTimeLayer;
      expect(dtBack.format, DateTimeStampFormat.calendarCard);
      expect(dtBack.isLive, isFalse);

      final q = QuestionLayer(id: 'q1', prompt: 'Favorite song?', hint: 'Reply here', style: StoryWidgetTheme.accent);
      final qBack = registry.fromJson(q.toJson()) as QuestionLayer;
      expect(qBack.prompt, 'Favorite song?');
      expect(qBack.style, StoryWidgetTheme.accent);

      final s = EmojiSliderLayer(id: 's1', prompt: 'Rate this', emoji: '😍', value: 1.5);
      expect(s.value, 1.0); // clamped
      final sBack = registry.fromJson(s.toJson()) as EmojiSliderLayer;
      expect(sBack.emoji, '😍');
      expect(sBack.value, 1.0);

      final target = DateTime.utc(2027, 1, 1, 0, 0, 0);
      final c = CountdownLayer(id: 'c1', title: 'New Year', targetIso: target.toIso8601String());
      expect(c.remainingAt(target.subtract(const Duration(hours: 2))), const Duration(hours: 2));
      final cBack = registry.fromJson(c.toJson()) as CountdownLayer;
      expect(cBack.title, 'New Year');
    });
  });

  testWidgets('AssetsBrowserSheet renders live widget previews by default and pills when configured', (tester) async {
    final prevConfig = StoryEditorConfig.instance;
    addTearDown(() => StoryEditorConfig.instance = prevConfig);

    final controller = StoryEditorController();
    addTearDown(controller.dispose);

    // Default preview mode shows actual widget UI previews.
    StoryEditorConfig.instance = const StoryEditorConfig();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AssetsBrowserSheet(controller: controller)),
      ),
    );
    expect(find.byTooltip('TIMER'), findsNothing);
    expect(find.byTooltip('IMAGE'), findsOneWidget);
    expect(find.byTooltip('LINK'), findsOneWidget);
    expect(find.byTooltip('DATE & TIME'), findsOneWidget);
    expect(find.byTooltip('QUESTION'), findsOneWidget);
    expect(find.byTooltip('SLIDER'), findsOneWidget);
    expect(find.byTooltip('COUNTDOWN'), findsOneWidget);
    expect(find.text('example.com'), findsOneWidget);
    expect(find.text('Ask me anything'), findsOneWidget);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Countdown'), findsOneWidget);

    // Explicit labelWithIcon mode restores compact icon + label pills.
    StoryEditorConfig.instance = const StoryEditorConfig(
      widgetDisplayStyle: WidgetDisplayStyle.labelWithIcon,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: const ValueKey('pills'),
          body: AssetsBrowserSheet(controller: controller),
        ),
      ),
    );
    expect(find.text('LINK'), findsOneWidget);
    expect(find.text('DATE & TIME'), findsOneWidget);
    expect(find.text('QUESTION'), findsOneWidget);
    expect(find.text('SLIDER'), findsOneWidget);
    expect(find.text('COUNTDOWN'), findsOneWidget);

    // Render every new widget card directly to verify zero layout/overflow errors.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const TimerPlugin().buildLayer(
                  tester.element(find.byType(Scaffold)),
                  TimerLayer(id: 't', durationSeconds: 90, label: 'Focus'),
                ),
                const PollsPlugin().buildLayer(
                  tester.element(find.byType(Scaffold)),
                  PollsLayer(id: 'p', question: 'Coffee or Tea?'),
                ),
                const LinkPlugin().buildLayer(
                  tester.element(find.byType(Scaffold)),
                  LinkLayer(id: 'l', url: 'https://example.com', label: 'Read more'),
                ),
                const DateTimePlugin().buildLayer(
                  tester.element(find.byType(Scaffold)),
                  DateTimeLayer(id: 'd', format: DateTimeStampFormat.datePill, isLive: false),
                ),
                const QuestionPlugin().buildLayer(
                  tester.element(find.byType(Scaffold)),
                  QuestionLayer(id: 'q'),
                ),
                const EmojiSliderPlugin().buildLayer(
                  tester.element(find.byType(Scaffold)),
                  EmojiSliderLayer(id: 's', prompt: 'Vibe check'),
                ),
                const CountdownPlugin().buildLayer(
                  tester.element(find.byType(Scaffold)),
                  CountdownLayer(id: 'c', title: 'Launch'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Coffee or Tea?'), findsOneWidget);
    expect(find.text('Read more'), findsOneWidget);
    expect(find.text('Ask me anything'), findsOneWidget);
    expect(find.text('Vibe check'), findsOneWidget);
    expect(find.text('Launch'), findsOneWidget);
  });

  test('ImagePlugin.resolvePreviewSources uses device photos when granted and web fallback when denied', () async {
    final prevGallery = ImagePlugin.galleryService;
    final prevPerms = ImagePlugin.permissionService;
    final tempDir = await Directory.systemTemp.createTemp('story_img_preview_');
    final f1 = File('${tempDir.path}/a.jpg')..writeAsBytesSync([0]);
    final f2 = File('${tempDir.path}/b.jpg')..writeAsBytesSync([1]);
    addTearDown(() async {
      ImagePlugin.galleryService = prevGallery;
      ImagePlugin.permissionService = prevPerms;
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    final perms = DefaultPermissionService()
      ..setMockStatus(StoryPermission.photos, StoryPermissionStatus.granted);
    ImagePlugin.permissionService = perms;
    ImagePlugin.galleryService = _FakeGallery([
      MediaAsset(id: '1', type: MediaAssetType.image, source: MediaAssetSource.gallery, url: f1.path, thumbnail: f1.path),
      MediaAsset(id: '2', type: MediaAssetType.image, source: MediaAssetSource.gallery, url: f2.path, thumbnail: f2.path),
    ]);

    final deviceSources = await ImagePlugin.resolvePreviewSources(random: math.Random(1));
    expect(deviceSources, [f1.path, f2.path]);

    perms.setMockStatus(StoryPermission.photos, StoryPermissionStatus.denied);
    final webSources = await ImagePlugin.resolvePreviewSources(random: math.Random(2));
    expect(webSources.length, 2);
    expect(webSources[0], startsWith('https://'));
    expect(webSources[1], startsWith('https://'));
    expect(webSources[0], isNot(equals(webSources[1])));
  });

  group('PollsLayer multi-option support', () {
    test('round-trips multiple options and stays backward-compatible with legacy option1/option2 JSON', () {
      final registry = PluginRegistry.builtIn();
      final multi = PollsLayer(
        id: 'p_multi',
        question: 'Best drink?',
        options: ['Coffee', 'Tea', 'Matcha', 'Juice'],
      );
      final restored = registry.fromJson(registry.toJson(multi)) as PollsLayer;
      expect(restored.options, ['Coffee', 'Tea', 'Matcha', 'Juice']);
      expect(restored.option1, 'Coffee');
      expect(restored.option2, 'Tea');

      final legacy = registry.fromJson({
        'widget': 'polls',
        'key': 'p_old',
        'question': 'Ready?',
        'option1': 'Yep',
        'option2': 'Nope',
      }) as PollsLayer;
      expect(legacy.options, ['Yep', 'Nope']);
    });

    testWidgets('Poll picker sheet lets user add extra options and renders all of them', (tester) async {
      PollsLayer? created;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  created = await PollsPlugin.showPickerSheet(context);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Favorite?');
      await tester.tap(find.text('Add option'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(3), 'Matcha');
      await tester.tap(find.text('Add Poll'));
      await tester.pumpAndSettle();

      expect(created, isNotNull);
      expect(created!.options, ['Yes', 'No', 'Matcha']);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => const PollsPlugin().buildLayer(context, created!),
            ),
          ),
        ),
      );
      expect(find.text('Favorite?'), findsOneWidget);
      expect(find.text('Yes'), findsOneWidget);
      expect(find.text('No'), findsOneWidget);
      expect(find.text('Matcha'), findsOneWidget);
    });
  });
}
