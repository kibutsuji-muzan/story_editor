import 'dart:async';

import 'package:flutter/material.dart';
import 'package:storia_sdk/editor.dart' as editor;
import 'package:storia_sdk/owner.dart' as owner;
import 'package:storia_sdk/storia_sdk.dart';
import 'package:storia_sdk/viewer.dart' as viewer;

import 'services/geolocator_location_fetcher.dart';
import 'services/image_picker_gallery_service.dart';
import 'services/relay_client.dart';

const _defaultRole = String.fromEnvironment('ROLE', defaultValue: '');

void main() {
  runApp(const StoryEditorDemoApp());
}

class StoryEditorDemoApp extends StatelessWidget {
  const StoryEditorDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Storia SDK Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: StoryDesignTokens.obsidian,
        colorScheme: const ColorScheme.dark(
          primary: StoryDesignTokens.azure,
          secondary: StoryDesignTokens.azureGlow,
          surface: StoryDesignTokens.carbon,
          error: StoryDesignTokens.danger,
        ),
      ),
      home: switch (_defaultRole) {
        'owner' => const _OwnerEditorPage(),
        'viewer' => const _ViewerFeedPage(),
        _ => const _RolePickerPage(),
      },
    );
  }
}

class _RolePickerPage extends StatelessWidget {
  const _RolePickerPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StoryDesignTokens.obsidian,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'storia_sdk',
                textAlign: TextAlign.center,
                style: StoryDesignTokens.uiStyle(34, weight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Two-device Owner ↔ Viewer demo',
                textAlign: TextAlign.center,
                style: StoryDesignTokens.uiStyle(
                  14,
                  color: StoryDesignTokens.inkSecondary,
                ),
              ),
              const SizedBox(height: 36),
              GlassPillButton(
                label: 'Post as Owner',
                primary: true,
                height: 52,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const _OwnerEditorPage()),
                ),
              ),
              const SizedBox(height: 14),
              GlassPillButton(
                label: 'Open as Viewer',
                height: 52,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const _ViewerFeedPage()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Device 1 (Owner): edit story -> tap Send -> publish over USB relay -> live OwnerView.
class _OwnerEditorPage extends StatefulWidget {
  const _OwnerEditorPage();

  @override
  State<_OwnerEditorPage> createState() => _OwnerEditorPageState();
}

class _OwnerEditorPageState extends State<_OwnerEditorPage> {
  final _relay = const StoryRelayClient();
  late final editor.StoryEditorController _controller;
  late final ImagePickerGalleryService _galleryService;
  bool _posting = false;

  @override
  void initState() {
    super.initState();
    _controller = editor.StoryEditorController();
    _galleryService = ImagePickerGalleryService();
    ImagePlugin.galleryService = _galleryService;
    ImagePlugin.hasMediaAccess = () async => true;
    LocationPlugin.currentLocationFetcher = fetchCurrentDeviceLocation;

    // Seed an interactive sample story so Owner can post right away or customize it.
    _controller.setBackground(
      const NetworkMediaSource(
        'gradient://FF111827,FF1D4ED8,FF0B0F1A',
        type: MediaType.image,
      ),
    );
    _controller.addLayer(
      PollsLayer(
        id: 'poll_live_1',
        question: 'Ship storia_sdk?',
        options: const ['Yes', 'Ship now'],
        transform: TransformData(
          matrix: Matrix4.translationValues(0, -110, 0),
        ),
      ),
    );
    _controller.addLayer(
      EmojiSliderLayer(
        id: 'slider_live_1',
        prompt: 'Rate the editor',
        emoji: '🔥',
        value: 0.72,
        transform: TransformData(
          matrix: Matrix4.translationValues(0, 75, 0),
        ),
      ),
    );
    _controller.addLayer(
      ReactionLayer(
        id: 'react_live_1',
        emoji: '🔥',
        transform: TransformData(
          matrix: Matrix4.translationValues(0, 210, 0),
        ),
      ),
    );
    _controller.deselect();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _publishAndOpenOwnerView() async {
    if (_posting) return;
    setState(() => _posting = true);
    final storyId = 'story_${DateTime.now().millisecondsSinceEpoch}';
    final layers = List<EditorLayer>.from(_controller.layers);

    final ok = await _relay.publishStory(
      id: storyId,
      authorName: 'Kaifi (Owner)',
      layers: layers,
      filterId: _controller.activeFilterId,
      effectId: _controller.activeEffectId,
      gradientColors: const [0xFF111827, 0xFF1D4ED8, 0xFF0B0F1A],
    );
    if (!mounted) return;
    setState(() => _posting = false);

    final story = owner.StoryFeedItem(
      id: storyId,
      authorName: 'Kaifi (Owner)',
      subtitle: ok ? 'Live · Posted' : 'Offline preview',
      segments: [
        owner.StorySegmentItem(
          id: 'seg_$storyId',
          layers: layers,
          filterId: _controller.activeFilterId,
          effectId: _controller.activeEffectId,
          placeholderGradient: const [
            Color(0xFF111827),
            Color(0xFF1D4ED8),
            Color(0xFF0B0F1A),
          ],
        ),
      ],
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _LiveOwnerViewPage(story: story, relay: _relay),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        editor.StoryEditor(
          controller: _controller,
          onTapSend: _publishAndOpenOwnerView,
          config: const editor.StoryEditorConfig(
            mediaApiKeys: MediaApiKeys(
              klipyApiKey: String.fromEnvironment('KLIPY_API_KEY'),
            ),
          ),
        ),
        if (_posting)
          const ColoredBox(
            color: Color(0x88000000),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}

class _LiveOwnerViewPage extends StatefulWidget {
  final owner.StoryFeedItem story;
  final StoryRelayClient relay;

  const _LiveOwnerViewPage({required this.story, required this.relay});

  @override
  State<_LiveOwnerViewPage> createState() => _LiveOwnerViewPageState();
}

class _LiveOwnerViewPageState extends State<_LiveOwnerViewPage> {
  Timer? _poller;
  owner.StoryOwnerInsights _insights = const owner.StoryOwnerInsights();

  @override
  void initState() {
    super.initState();
    _refresh();
    _poller = Timer.periodic(const Duration(milliseconds: 1200), (_) => _refresh());
  }

  Future<void> _refresh() async {
    final next = await widget.relay.fetchInsights();
    if (mounted) setState(() => _insights = next);
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return owner.StoryOwnerView(
      story: widget.story,
      insights: _insights,
      onAddMore: () => Navigator.of(context).pop(),
      onDeleteSegment: () => Navigator.of(context).pop(),
    );
  }
}

/// Device 2 (Viewer): waits for Owner's posted story, opens StoryViewerScreen,
/// and sends live views, votes, slider values, questions, reactions, and replies.
class _ViewerFeedPage extends StatefulWidget {
  const _ViewerFeedPage();

  @override
  State<_ViewerFeedPage> createState() => _ViewerFeedPageState();
}

class _ViewerFeedPageState extends State<_ViewerFeedPage> {
  final _relay = const StoryRelayClient();
  Timer? _poller;
  viewer.StoryFeedItem? _story;
  String? _reportedStoryId;

  static const _viewerId = 'tablet_sm_x115';
  static const _viewerName = 'SM-X115 Viewer';

  @override
  void initState() {
    super.initState();
    _poll();
    _poller = Timer.periodic(const Duration(seconds: 1), (_) => _poll());
  }

  Future<void> _poll() async {
    final story = await _relay.fetchStory();
    if (!mounted || story == null) return;
    if (_story?.id != story.id) {
      setState(() => _story = story);
      if (_reportedStoryId != story.id) {
        _reportedStoryId = story.id;
        await _relay.reportView(viewerId: _viewerId, name: _viewerName);
      }
    }
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final story = _story;
    if (story == null) {
      return Scaffold(
        backgroundColor: StoryDesignTokens.obsidian,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: StoryDesignTokens.azure),
                const SizedBox(height: 18),
                Text(
                  'Waiting for Owner to post…',
                  style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  'Listening on USB relay http://127.0.0.1:8787',
                  textAlign: TextAlign.center,
                  style: StoryDesignTokens.uiStyle(
                    12.5,
                    color: StoryDesignTokens.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return viewer.StoryViewerScreen(
      key: ValueKey(story.id),
      story: story,
      onWidgetInteraction: (event) => _relay.reportInteraction(
        viewerId: _viewerId,
        viewerName: _viewerName,
        layerId: event.layerId,
        widgetType: event.widgetType,
        payload: event.payload,
      ),
      onReaction: () => _relay.reportInteraction(
        viewerId: _viewerId,
        viewerName: _viewerName,
        layerId: 'story_reaction',
        widgetType: 'reaction',
        payload: const {'emoji': '❤️'},
      ),
      onReply: (msg) => _relay.reportInteraction(
        viewerId: _viewerId,
        viewerName: _viewerName,
        layerId: 'reply',
        widgetType: 'reply',
        payload: {'message': msg},
      ),
    );
  }
}
