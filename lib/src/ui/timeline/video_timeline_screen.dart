import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';

import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/media_source.dart';
import '../../features/polls/polls_layer.dart';
import '../../features/polls/polls_plugin.dart';
import '../../plugins/plugin_registry.dart';
import '../../themes/story_design_tokens.dart';
import '../../timeline/timeline_engine.dart';
import '../../widgets/hud_primitives.dart';

/// Multi-track Video Timeline Editor backed by [TimelineEngine] with real
/// monotonic playback, adaptive zoom/ruler, scrubbing playhead, separate
/// non-overlapping element rows that minimize to a slim line when unselected,
/// head/tail trimming, splitting, speed scaling, clip reordering, quick Poll
/// creation, per-row lock/mute/hide, and undo/redo.
class VideoTimelineScreen extends StatefulWidget {
  final Duration totalDuration;
  final StoryEditorController? controller;
  final PluginRegistry? pluginRegistry;
  final List<TimelineClip>? initialClips;
  final VoidCallback? onExport;
  final ValueChanged<Map<String, dynamic>>? onTimelineChanged;

  const VideoTimelineScreen({
    super.key,
    this.totalDuration = const Duration(seconds: 15),
    this.controller,
    this.pluginRegistry,
    this.initialClips,
    this.onExport,
    this.onTimelineChanged,
  });

  @override
  State<VideoTimelineScreen> createState() => _VideoTimelineScreenState();
}

class _VideoTimelineScreenState extends State<VideoTimelineScreen>
    with SingleTickerProviderStateMixin {
  static const double _basePixelsPerSecond = 60.0;
  static const double _minZoom = 0.5;
  static const double _maxZoom = 4.0;
  static const double _expandedTrackHeight = 48.0;
  static const double _collapsedTrackHeight = 18.0;
  static const double _trackGap = 6.0;
  static const double _rulerHeight = 28.0;
  static const double _railWidth = 54.0;
  static const double _leadingPad = 14.0;
  static const double _trailingPad = 48.0;
  static const double _maxTracksViewportHeight = 210.0;

  late final TimelineEngine _engine;
  late final Ticker _ticker;
  final Stopwatch _stopwatch = Stopwatch();
  final ScrollController _hScroll = ScrollController();

  /// Standalone preview cache for Poll widgets created directly in Timeline
  /// when no [StoryEditorController] is attached.
  final Map<String, PollsLayer> _standalonePolls = {};

  Duration _lastTickElapsed = Duration.zero;
  double _zoom = 1.0;
  bool _playing = false;
  VideoPlayerController? _videoController;
  bool _videoReady = false;
  String? _videoPath;

  double get _pps => _basePixelsPerSecond * _zoom;

  @override
  void initState() {
    super.initState();
    _engine = widget.initialClips != null
        ? TimelineEngine(
            initialClips: widget.initialClips!,
            fallbackDuration: widget.totalDuration,
          )
        : TimelineEngine.fromEditor(
            controller: widget.controller,
            pluginRegistry: widget.pluginRegistry,
            fallbackDuration: widget.totalDuration,
          );
    _ticker = createTicker(_onTick);
    _initPreviewVideo();
  }

  Future<void> _initPreviewVideo() async {
    final bg = widget.controller?.state.background;
    if (bg == null || bg.type != MediaType.video) return;
    VideoPlayerController? vc;
    try {
      if (bg is FileMediaSource) {
        _videoPath = bg.file.path;
        vc = VideoPlayerController.file(bg.file);
      } else if (bg is NetworkMediaSource) {
        _videoPath = bg.url;
        vc = VideoPlayerController.networkUrl(Uri.parse(bg.url));
      } else if (bg is AssetMediaSource) {
        _videoPath = bg.path;
        vc = VideoPlayerController.asset(bg.path);
      }
      if (vc == null) return;
      _videoController = vc;
      await vc.initialize();
      if (!mounted) return;
      await vc.setLooping(false);
      await _syncVideoToPlayhead(forceSeek: true);
      setState(() => _videoReady = true);
    } catch (_) {
      _videoReady = false;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _stopwatch.stop();
    _hScroll.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  void _notifyTimeline() {
    widget.onTimelineChanged?.call(_engine.toJson());
  }

  void _onTick(Duration _) {
    if (!_playing || !mounted) return;
    final now = _stopwatch.elapsed;
    final delta = now - _lastTickElapsed;
    _lastTickElapsed = now;
    if (delta <= Duration.zero) return;

    final next = TimelineEngine.advancePlayhead(
      _engine.playhead,
      delta,
      _engine.totalDuration,
      loop: true,
    );
    setState(() => _engine.setPlayhead(next));
    _autoFollowPlayhead();
    _syncVideoToPlayhead();
  }

  void _autoFollowPlayhead() {
    if (!_hScroll.hasClients) return;
    final px = _leadingPad + _engine.playhead.inMicroseconds / 1e6 * _pps;
    final viewW = _hScroll.position.viewportDimension;
    final offset = _hScroll.offset;
    if (px > offset + viewW * 0.85 || px < offset) {
      final target = (px - viewW * 0.25)
          .clamp(0.0, _hScroll.position.maxScrollExtent);
      _hScroll.jumpTo(target);
    }
  }

  Future<void> _syncVideoToPlayhead({bool forceSeek = false}) async {
    final vc = _videoController;
    if (vc == null || !_videoReady) return;
    final activeVid =
        _engine.activeClipAt(TimelineTrackKind.video, _engine.playhead);
    final anyAudioMuted = _engine.trackState(TimelineTrackKind.audio).muted ||
        _engine
            .rows
            .where((r) => r.kind == TimelineTrackKind.audio)
            .any((r) => r.muted);
    final muted = anyAudioMuted ||
        _engine.trackState(TimelineTrackKind.video).muted ||
        (activeVid?.muted ?? false);
    vc.setVolume(muted ? 0.0 : (activeVid?.volume ?? 1.0));
    if (activeVid != null) {
      vc.setPlaybackSpeed(activeVid.speed.clamp(0.25, 4.0));
      if (forceSeek) {
        final srcPos = activeVid.sourceTimeAt(_engine.playhead);
        final clamped = srcPos > vc.value.duration ? vc.value.duration : srcPos;
        await vc.seekTo(clamped);
      }
    }
  }

  void _togglePlayback() {
    HapticFeedback.selectionClick();
    if (_playing) {
      _ticker.stop();
      _stopwatch.stop();
      _videoController?.pause();
      setState(() => _playing = false);
      return;
    }
    if (_engine.playhead >= _engine.totalDuration) {
      _engine.setPlayhead(Duration.zero);
    }
    _lastTickElapsed = Duration.zero;
    _stopwatch
      ..reset()
      ..start();
    _ticker.start();
    _syncVideoToPlayhead(forceSeek: true);
    if (_videoReady && !_engine.trackState(TimelineTrackKind.video).hidden) {
      _videoController?.play();
    }
    setState(() => _playing = true);
  }

  void _seekTo(Duration pos) {
    setState(() => _engine.setPlayhead(pos));
    _syncVideoToPlayhead(forceSeek: true);
  }

  void _stepBy(Duration delta) {
    HapticFeedback.selectionClick();
    _seekTo(_engine.playhead + delta);
  }

  void _setZoom(double nextZoom) {
    final clamped = nextZoom.clamp(_minZoom, _maxZoom);
    if ((clamped - _zoom).abs() < 0.01) return;
    HapticFeedback.selectionClick();
    setState(() => _zoom = clamped);
  }

  void _scrubFromLocalX(double localX) {
    final secs = ((localX - _leadingPad) / _pps)
        .clamp(0.0, _engine.totalDuration.inMicroseconds / 1e6);
    _seekTo(Duration(microseconds: (secs * 1e6).round()));
  }

  void _splitSelected() {
    if (_engine.splitClipAt(_engine.selectedClipId ?? '', _engine.playhead)) {
      HapticFeedback.mediumImpact();
      setState(() {});
      _notifyTimeline();
    }
  }

  void _deleteSelected() {
    final id = _engine.selectedClipId;
    if (id != null && _engine.deleteClip(id)) {
      HapticFeedback.mediumImpact();
      setState(() {});
      _notifyTimeline();
    }
  }

  void _addClip() {
    HapticFeedback.selectionClick();
    final created = _engine.addClip(template: _engine.selectedClip);
    if (created != null) {
      setState(() {});
      _notifyTimeline();
    }
  }

  Future<void> _addPollWidget() async {
    final created = await PollsPlugin.showPickerSheet(
      context,
      controller: widget.controller,
    );
    if (created == null || !mounted) return;
    if (widget.controller == null) {
      _standalonePolls[created.id] = created;
    }
    // Insert a separate non-overlapping row beneath existing elements.
    final defaultEnd = _engine.totalDuration;
    final start = _engine.playhead;
    final maxDur = defaultEnd - start;
    final span = maxDur >= const Duration(seconds: 4)
        ? const Duration(seconds: 4)
        : (maxDur >= TimelineClip.minDuration
            ? maxDur
            : const Duration(seconds: 4));
    _engine.addOverlayClip(
      label: created.question,
      start: start,
      duration: span,
      layerId: created.id,
      colorValue: 0xFF64D2FF,
    );
    setState(() {});
    _notifyTimeline();
  }

  void _undo() {
    if (_engine.undo()) {
      HapticFeedback.selectionClick();
      setState(() {});
      _notifyTimeline();
    }
  }

  void _redo() {
    if (_engine.redo()) {
      HapticFeedback.selectionClick();
      setState(() {});
      _notifyTimeline();
    }
  }

  Future<void> _openSpeedSheet() async {
    final clip = _engine.selectedClip;
    if (clip == null || _engine.isClipLocked(clip)) return;
    const presets = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0, 4.0];
    double value = clip.speed;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => StoryModalSheet(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text('Speed',
                      style: StoryDesignTokens.uiStyle(16, weight: FontWeight.w600)),
                  const Spacer(),
                  Text(
                    '${value.toStringAsFixed(value == value.roundToDouble() ? 1 : 2)}×',
                    style: StoryDesignTokens.monoStyle(
                      14,
                      color: StoryDesignTokens.azureGlow,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SliderTheme(
                data: SliderTheme.of(ctx).copyWith(
                  trackHeight: 4,
                  activeTrackColor: StoryDesignTokens.azure,
                  inactiveTrackColor: StoryDesignTokens.slate,
                  thumbColor: Colors.white,
                ),
                child: Slider(
                  min: TimelineClip.minSpeed,
                  max: TimelineClip.maxSpeed,
                  value: value,
                  onChanged: (v) => setSheetState(() => value = v),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final p in presets)
                    GestureDetector(
                      onTap: () => setSheetState(() => value = p),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: (value - p).abs() < 0.02
                              ? StoryDesignTokens.azure
                              : StoryDesignTokens.graphite,
                          borderRadius:
                              BorderRadius.circular(StoryDesignTokens.radiusPill),
                        ),
                        child: Text(
                          '$p×',
                          style: StoryDesignTokens.monoStyle(
                            12,
                            color: Colors.white,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              GlassPillButton(
                label: 'Apply',
                primary: true,
                height: 44,
                onPressed: () {
                  Navigator.pop(ctx);
                  if (_engine.setClipSpeed(clip.id, value)) {
                    setState(() {});
                    _syncVideoToPlayhead();
                    _notifyTimeline();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openReorderSheet() async {
    final videoClips = _engine.clipsForTrack(TimelineTrackKind.video);
    if (videoClips.length < 2 || _engine.trackState(TimelineTrackKind.video).locked) {
      return;
    }
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final current = _engine.clipsForTrack(TimelineTrackKind.video);
          return StoryModalSheet(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Reorder Clips',
                    style: StoryDesignTokens.uiStyle(16, weight: FontWeight.w600)),
                const SizedBox(height: 12),
                for (int i = 0; i < current.length; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: current[i].id == _engine.selectedClipId
                          ? StoryDesignTokens.azure.withValues(alpha: 0.18)
                          : StoryDesignTokens.graphite,
                      borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
                      border: StoryDesignTokens.hairlineBorder(
                        current[i].id == _engine.selectedClipId ? 0.35 : 0.08,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${i + 1}',
                          style: StoryDesignTokens.monoStyle(
                            12,
                            color: StoryDesignTokens.inkMuted,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            current[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StoryDesignTokens.uiStyle(13, weight: FontWeight.w500),
                          ),
                        ),
                        Text(
                          TimelineEngine.formatTime(current[i].duration),
                          style: StoryDesignTokens.monoStyle(
                            11,
                            color: StoryDesignTokens.inkSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: i == 0
                              ? null
                              : () {
                                  if (_engine.reorderVideoClip(current[i].id, -1)) {
                                    HapticFeedback.selectionClick();
                                    setSheetState(() {});
                                    setState(() {});
                                    _notifyTimeline();
                                  }
                                },
                          icon: const Icon(LucideIcons.chevronUp, size: 16),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: i == current.length - 1
                              ? null
                              : () {
                                  if (_engine.reorderVideoClip(current[i].id, 1)) {
                                    HapticFeedback.selectionClick();
                                    setSheetState(() {});
                                    setState(() {});
                                    _notifyTimeline();
                                  }
                                },
                          icon: const Icon(LucideIcons.chevronDown, size: 16),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActiveOverlayPreview(BuildContext context, TimelineClip clip) {
    final lid = clip.layerId;
    if (lid != null) {
      final editorLayer = widget.controller?.layerById(lid);
      if (editorLayer != null) {
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160, maxHeight: 96),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: IgnorePointer(
              child: (widget.pluginRegistry ?? PluginRegistry.instance)
                  .buildLayer(context, editorLayer),
            ),
          ),
        );
      }
      final localPoll = _standalonePolls[lid];
      if (localPoll != null) {
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160, maxHeight: 96),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: IgnorePointer(
              child: const PollsPlugin().buildLayer(context, localPoll),
            ),
          ),
        );
      }
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
        border: StoryDesignTokens.hairlineBorder(0.12),
      ),
      child: Text(
        clip.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: StoryDesignTokens.uiStyle(11, weight: FontWeight.w600),
      ),
    );
  }

  Widget _buildPreviewMonitor(BuildContext context) {
    final bg = widget.controller?.state.background;
    final videoHidden = _engine.trackState(TimelineTrackKind.video).hidden;
    final activeOverlays =
        _engine.activeClipsAt(TimelineTrackKind.overlay, _engine.playhead);
    final activeVideo =
        _engine.activeClipAt(TimelineTrackKind.video, _engine.playhead);
    final audioMuted = _engine.trackState(TimelineTrackKind.audio).muted ||
        _engine.rows
            .where((r) => r.kind == TimelineTrackKind.audio)
            .any((r) => r.muted);

    Widget content;
    if (videoHidden || activeVideo == null) {
      content = const ColoredBox(color: Color(0xFF0A0A0D));
    } else if (_videoReady && _videoController != null && _videoPath != null) {
      content = FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: _videoController!.value.size.width,
          height: _videoController!.value.size.height,
          child: VideoPlayer(_videoController!),
        ),
      );
    } else if (bg != null && bg.type == MediaType.image) {
      content = switch (bg) {
        FileMediaSource f => Image.file(f.file, fit: BoxFit.cover),
        NetworkMediaSource n => Image.network(n.url, fit: BoxFit.cover),
        AssetMediaSource a => Image.asset(a.path, fit: BoxFit.cover),
        MemoryMediaSource m => Image.memory(m.bytes, fit: BoxFit.cover),
        _ => const SizedBox.shrink(),
      };
    } else {
      content = const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF172235), Color(0xFF141418)],
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: _togglePlayback,
      child: AspectRatio(
        aspectRatio: 9 / 16,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(StoryDesignTokens.radiusCard),
            border: StoryDesignTokens.hairlineBorder(0.12),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              content,
              if (activeOverlays.isNotEmpty)
                Positioned(
                  top: 12,
                  left: 10,
                  right: 10,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final ov in activeOverlays.take(3))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: _buildActiveOverlayPreview(context, ov),
                        ),
                    ],
                  ),
                ),
              if (audioMuted)
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.56),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.volumeX,
                      size: 13,
                      color: StoryDesignTokens.inkSecondary,
                    ),
                  ),
                ),
              if (!_playing)
                Center(
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.52),
                      shape: BoxShape.circle,
                      border: StoryDesignTokens.hairlineBorder(0.16),
                    ),
                    child: const Icon(
                      LucideIcons.play,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              Positioned(
                left: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.56),
                    borderRadius:
                        BorderRadius.circular(StoryDesignTokens.radiusPill),
                  ),
                  child: Text(
                    TimelineEngine.formatTime(_engine.playhead),
                    style: StoryDesignTokens.monoStyle(
                      10.5,
                      color: Colors.white,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _engine.totalDuration;
    final rows = _engine.rows;
    final selected = _engine.selectedClip;
    final canSplit = _engine.canSplitAt(selected?.id, _engine.playhead);
    final canEditSelected = selected != null && !_engine.isClipLocked(selected);
    final canReorder =
        _engine.clipsForTrack(TimelineTrackKind.video).length >= 2 &&
            !_engine.trackState(TimelineTrackKind.video).locked;
    final contentWidth = math.max(
      320.0,
      _leadingPad + (total.inMicroseconds / 1e6) * _pps + _trailingPad,
    );
    final playheadX =
        _leadingPad + (_engine.playhead.inMicroseconds / 1e6) * _pps;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final rowAnimDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return Scaffold(
      backgroundColor: StoryDesignTokens.obsidian,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  GlassCircleButton(
                    icon: LucideIcons.x,
                    size: 36,
                    iconSize: 16,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 8),
                  GlassCircleButton(
                    icon: LucideIcons.undo2,
                    size: 34,
                    iconSize: 15,
                    tooltip: 'Undo',
                    onPressed: _engine.canUndo ? _undo : null,
                  ),
                  const SizedBox(width: 6),
                  GlassCircleButton(
                    icon: LucideIcons.redo2,
                    size: 34,
                    iconSize: 15,
                    tooltip: 'Redo',
                    onPressed: _engine.canRedo ? _redo : null,
                  ),
                  Expanded(
                    child: Text(
                      'Timeline',
                      textAlign: TextAlign.center,
                      style: StoryDesignTokens.uiStyle(15, weight: FontWeight.w600),
                    ),
                  ),
                  GlassPillButton(
                    label: 'Export',
                    primary: true,
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    fontSize: 12.5,
                    onPressed: widget.onExport,
                  ),
                ],
              ),
            ),

            // Live 9:16 Preview Monitor
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: _buildPreviewMonitor(context),
                ),
              ),
            ),

            // Transport + Zoom Bar
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: StoryDesignTokens.carbon,
                border: Border(
                  top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Step back',
                    onPressed: () => _stepBy(const Duration(milliseconds: -100)),
                    icon: const Icon(
                      LucideIcons.chevronLeft,
                      size: 16,
                      color: StoryDesignTokens.inkSecondary,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: _playing ? 'Pause' : 'Play',
                    onPressed: _togglePlayback,
                    icon: Icon(
                      _playing ? LucideIcons.pause : LucideIcons.play,
                      size: 18,
                      color: StoryDesignTokens.azureGlow,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Step forward',
                    onPressed: () => _stepBy(const Duration(milliseconds: 100)),
                    icon: const Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: StoryDesignTokens.inkSecondary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    TimelineEngine.formatTime(_engine.playhead),
                    style: StoryDesignTokens.monoStyle(
                      12,
                      color: StoryDesignTokens.inkPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    ' / ${TimelineEngine.formatTime(total)}',
                    style: StoryDesignTokens.monoStyle(
                      11.5,
                      color: StoryDesignTokens.inkMuted,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Zoom out',
                    onPressed: () => _setZoom(_zoom - 0.25),
                    icon: const Icon(
                      LucideIcons.zoomOut,
                      size: 16,
                      color: StoryDesignTokens.inkSecondary,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _setZoom(1.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: StoryDesignTokens.graphite,
                        borderRadius:
                            BorderRadius.circular(StoryDesignTokens.radiusPill),
                      ),
                      child: Text(
                        '${_zoom.toStringAsFixed(1)}×',
                        style: StoryDesignTokens.monoStyle(
                          10.5,
                          color: StoryDesignTokens.inkSecondary,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Zoom in',
                    onPressed: () => _setZoom(_zoom + 0.25),
                    icon: const Icon(
                      LucideIcons.zoomIn,
                      size: 16,
                      color: StoryDesignTokens.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),

            // Multi-Track Separate Element Rows (minimized to slim lines when unselected)
            Container(
              color: const Color(0xFF0C0C0F),
              padding: const EdgeInsets.symmetric(vertical: 8),
              constraints: const BoxConstraints(maxHeight: _maxTracksViewportHeight),
              child: SingleChildScrollView(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fixed left track headers kept aligned row-for-row with lanes
                    SizedBox(
                      width: _railWidth,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8, top: _rulerHeight),
                        child: Column(
                          children: [
                            for (final row in rows) ...[
                              _TrackHeader(
                                key: ValueKey('hdr_${row.key}'),
                                row: row,
                                expanded: row.containsClipId(_engine.selectedClipId),
                                height: row.containsClipId(_engine.selectedClipId)
                                    ? _expandedTrackHeight
                                    : _collapsedTrackHeight,
                                duration: rowAnimDuration,
                                onSelect: () {
                                  if (row.clips.isNotEmpty) {
                                    HapticFeedback.selectionClick();
                                    setState(() => _engine.selectClip(row.clips.first.id));
                                  }
                                },
                                onTogglePrimary: () {
                                  if (row.kind == TimelineTrackKind.audio) {
                                    _engine.toggleRowMute(row.key, row.kind);
                                  } else {
                                    _engine.toggleRowHidden(row.key, row.kind);
                                  }
                                  setState(() {});
                                  _syncVideoToPlayhead();
                                  _notifyTimeline();
                                },
                                onToggleLock: () {
                                  setState(() =>
                                      _engine.toggleRowLock(row.key, row.kind));
                                  _notifyTimeline();
                                },
                              ),
                              const SizedBox(height: _trackGap),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),

                    // Horizontally scrollable ruler + separate rows + full-height playhead
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _hScroll,
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        child: SizedBox(
                          width: contentWidth,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Time Ruler
                                  SizedBox(
                                    height: _rulerHeight,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTapDown: (d) =>
                                          _scrubFromLocalX(d.localPosition.dx),
                                      onHorizontalDragUpdate: (d) =>
                                          _scrubFromLocalX(d.localPosition.dx),
                                      child: CustomPaint(
                                        painter: _RulerPainter(
                                          total: total,
                                          pixelsPerSecond: _pps,
                                          leadingPad: _leadingPad,
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Each element gets its own separate row!
                                  for (final row in rows) ...[
                                    _buildRowLane(
                                      row: row,
                                      expanded: row
                                          .containsClipId(_engine.selectedClipId),
                                      duration: rowAnimDuration,
                                    ),
                                    const SizedBox(height: _trackGap),
                                  ],
                                ],
                              ),

                              // Playhead Needle spanning ruler & every row dynamically
                              Positioned(
                                top: 0,
                                bottom: _trackGap,
                                left: playheadX - 8,
                                width: 16,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.translucent,
                                  onHorizontalDragUpdate: (d) {
                                    _scrubFromLocalX(playheadX + d.delta.dx);
                                  },
                                  child: IgnorePointer(
                                    child: Column(
                                      children: [
                                        Container(
                                          width: 10,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(3),
                                          ),
                                        ),
                                        Expanded(
                                          child: Container(
                                            width: 2,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Action Bar (includes quick Poll widget action)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              decoration: BoxDecoration(
                color: StoryDesignTokens.carbon,
                border: Border(
                  top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _TimelineTool(
                    icon: LucideIcons.scissors,
                    label: 'Split',
                    enabled: canSplit,
                    active: canSplit,
                    onTap: _splitSelected,
                  ),
                  _TimelineTool(
                    icon: LucideIcons.arrowLeftRight,
                    label: 'Reorder',
                    enabled: canReorder,
                    onTap: _openReorderSheet,
                  ),
                  _TimelineTool(
                    icon: LucideIcons.gauge,
                    label: 'Speed',
                    enabled: canEditSelected,
                    onTap: _openSpeedSheet,
                  ),
                  _TimelineTool(
                    icon: LucideIcons.plus,
                    label: 'Clip',
                    enabled: !_engine
                        .trackState(selected?.track ?? TimelineTrackKind.video)
                        .locked,
                    onTap: _addClip,
                  ),
                  _TimelineTool(
                    icon: LucideIcons.barChart2,
                    label: 'Poll',
                    enabled: true,
                    onTap: _addPollWidget,
                  ),
                  _TimelineTool(
                    icon: LucideIcons.trash2,
                    label: 'Delete',
                    enabled: canEditSelected,
                    color: StoryDesignTokens.danger,
                    onTap: _deleteSelected,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRowLane({
    required TimelineRow row,
    required bool expanded,
    required Duration duration,
  }) {
    final dimmed = row.hidden || row.muted;
    final height = expanded ? _expandedTrackHeight : _collapsedTrackHeight;

    return AnimatedContainer(
      key: ValueKey('lane_${row.key}'),
      duration: duration,
      curve: StoryDesignTokens.curveSheet,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: expanded ? 0.035 : 0.015),
        borderRadius: BorderRadius.circular(expanded ? 12 : 9),
      ),
      child: Opacity(
        opacity: dimmed ? 0.36 : 1.0,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final clip in row.clips)
              _buildClipBar(
                clip,
                expanded: expanded,
                locked: row.locked,
                duration: duration,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildClipBar(
    TimelineClip clip, {
    required bool expanded,
    required bool locked,
    required Duration duration,
  }) {
    final selected = clip.id == _engine.selectedClipId;
    final left =
        _leadingPad + (clip.timelineStart.inMicroseconds / 1e6) * _pps;
    final width = math.max(
      24.0,
      (clip.duration.inMicroseconds / 1e6) * _pps,
    );
    final accent = Color(clip.colorValue);

    return Positioned(
      left: left,
      width: width,
      top: 0,
      bottom: 0,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _engine.selectClip(clip.id));
        },
        onHorizontalDragStart:
            (!expanded || locked || clip.track == TimelineTrackKind.video)
                ? null
                : (_) => _engine.beginGesture(),
        onHorizontalDragUpdate:
            (!expanded || locked || clip.track == TimelineTrackKind.video)
                ? null
                : (d) {
                    final deltaUs = ((d.delta.dx / _pps) * 1e6).round();
                    final target =
                        clip.timelineStart + Duration(microseconds: deltaUs);
                    if (_engine.moveClip(clip.id, target, snap: true)) {
                      setState(() {});
                    }
                  },
        onHorizontalDragEnd:
            (!expanded || locked || clip.track == TimelineTrackKind.video)
                ? null
                : (_) => _notifyTimeline(),
        child: expanded
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Container(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: selected ? 0.30 : 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected
                          ? Colors.white
                          : accent.withValues(alpha: 0.72),
                      width: selected ? 1.8 : 1.0,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (clip.sourceType == TimelineClipSourceType.audio)
                        CustomPaint(
                          painter: _WaveformPainter(
                            color: accent.withValues(alpha: 0.65),
                            seed: clip.id.hashCode,
                          ),
                        ),
                      Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: selected ? 14 : 9),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                clip.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: StoryDesignTokens.uiStyle(
                                  11,
                                  color: Colors.white,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if ((clip.speed - 1.0).abs() > 0.02 && width > 78)
                              Container(
                                margin: const EdgeInsets.only(left: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${clip.speed.toStringAsFixed(1)}×',
                                  style: StoryDesignTokens.monoStyle(
                                    9.5,
                                    color: Colors.white,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (selected && !locked) ...[
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: 12,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onHorizontalDragStart: (_) => _engine.beginGesture(),
                            onHorizontalDragUpdate: (d) {
                              final deltaUs =
                                  ((d.delta.dx / _pps) * 1e6).round();
                              if (_engine.trimClip(
                                clip.id,
                                timelineStartDelta:
                                    Duration(microseconds: deltaUs),
                                recordHistory: false,
                              )) {
                                setState(() {});
                              }
                            },
                            onHorizontalDragEnd: (_) => _notifyTimeline(),
                            child: const _TrimHandle(isLeft: true),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: 12,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onHorizontalDragStart: (_) => _engine.beginGesture(),
                            onHorizontalDragUpdate: (d) {
                              final deltaUs =
                                  ((d.delta.dx / _pps) * 1e6).round();
                              if (_engine.trimClip(
                                clip.id,
                                timelineEndDelta:
                                    Duration(microseconds: deltaUs),
                                recordHistory: false,
                              )) {
                                setState(() {});
                              }
                            },
                            onHorizontalDragEnd: (_) => _notifyTimeline(),
                            child: const _TrimHandle(isLeft: false),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            // Minimized line representation when unselected (keeps generous tap zone!)
            : Center(
                child: AnimatedContainer(
                  duration: duration,
                  curve: StoryDesignTokens.curveSheet,
                  height: 6,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.85),
                    borderRadius:
                        BorderRadius.circular(StoryDesignTokens.radiusPill),
                  ),
                ),
              ),
      ),
    );
  }
}

class _TrimHandle extends StatelessWidget {
  final bool isLeft;
  const _TrimHandle({required this.isLeft});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.horizontal(
          left: isLeft ? const Radius.circular(10) : Radius.zero,
          right: isLeft ? Radius.zero : const Radius.circular(10),
        ),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 2,
        height: 16,
        decoration: BoxDecoration(
          color: StoryDesignTokens.obsidian.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _TrackHeader extends StatelessWidget {
  final TimelineRow row;
  final bool expanded;
  final double height;
  final Duration duration;
  final VoidCallback onSelect;
  final VoidCallback onTogglePrimary;
  final VoidCallback onToggleLock;

  const _TrackHeader({
    super.key,
    required this.row,
    required this.expanded,
    required this.height,
    required this.duration,
    required this.onSelect,
    required this.onTogglePrimary,
    required this.onToggleLock,
  });

  IconData get _icon => switch (row.kind) {
        TimelineTrackKind.video => LucideIcons.film,
        TimelineTrackKind.audio => LucideIcons.music,
        TimelineTrackKind.overlay => LucideIcons.layers,
      };

  @override
  Widget build(BuildContext context) {
    final isAudio = row.kind == TimelineTrackKind.audio;
    final off = isAudio ? row.muted : row.hidden;
    final color = Color(row.colorValue);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      child: AnimatedContainer(
        duration: duration,
        curve: StoryDesignTokens.curveSheet,
        height: height,
        decoration: BoxDecoration(
          color: expanded ? StoryDesignTokens.graphite : Colors.transparent,
          borderRadius: BorderRadius.circular(expanded ? 12 : 9),
          border: expanded ? StoryDesignTokens.hairlineBorder(0.08) : null,
        ),
        child: LayoutBuilder(
          builder: (_, constraints) => constraints.maxHeight >= 36
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _icon,
                      size: 13,
                      color: off ? StoryDesignTokens.inkMuted : color,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: onTogglePrimary,
                          child: Icon(
                            isAudio
                                ? (row.muted
                                    ? LucideIcons.volumeX
                                    : LucideIcons.volume2)
                                : (row.hidden
                                    ? LucideIcons.eyeOff
                                    : LucideIcons.eye),
                            size: 12,
                            color: off
                                ? StoryDesignTokens.danger
                                : StoryDesignTokens.inkMuted,
                          ),
                        ),
                        const SizedBox(width: 7),
                        GestureDetector(
                          onTap: onToggleLock,
                          child: Icon(
                            row.locked ? LucideIcons.lock : LucideIcons.unlock,
                            size: 12,
                            color: row.locked
                                ? StoryDesignTokens.azureGlow
                                : StoryDesignTokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              // Compact line-mode rail marker (never overflows during height tween)
              : Center(
                  child: Container(
                    width: 18,
                    height: 6,
                    decoration: BoxDecoration(
                      color: off
                          ? StoryDesignTokens.inkMuted.withValues(alpha: 0.35)
                          : color.withValues(alpha: 0.85),
                      borderRadius:
                          BorderRadius.circular(StoryDesignTokens.radiusPill),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _TimelineTool extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;
  final bool active;
  final Color? color;
  final VoidCallback onTap;

  const _TimelineTool({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.active = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final fg = !enabled
        ? StoryDesignTokens.inkMuted.withValues(alpha: 0.42)
        : (color ??
            (active
                ? StoryDesignTokens.azureGlow
                : StoryDesignTokens.inkSecondary));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(height: 4),
            Text(
              label,
              style: StoryDesignTokens.uiStyle(10.5, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  final Duration total;
  final double pixelsPerSecond;
  final double leadingPad;

  _RulerPainter({
    required this.total,
    required this.pixelsPerSecond,
    required this.leadingPad,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final interval = TimelineEngine.rulerTickInterval(pixelsPerSecond);
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.24)
      ..strokeWidth = 1;
    final minorPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1;

    final maxMs = total.inMilliseconds;
    final stepMs = interval.inMilliseconds;
    for (int ms = 0; ms <= maxMs + stepMs; ms += stepMs) {
      final x = leadingPad + (ms / 1000.0) * pixelsPerSecond;
      if (x > size.width) break;
      canvas.drawLine(
        Offset(x, size.height - 8),
        Offset(x, size.height),
        tickPaint,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: TimelineEngine.formatRulerTick(Duration(milliseconds: ms)),
          style: StoryDesignTokens.monoStyle(
            9,
            color: StoryDesignTokens.inkMuted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final labelX = (x - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(labelX, 2));

      final halfX = leadingPad + ((ms + stepMs / 2) / 1000.0) * pixelsPerSecond;
      if (halfX <= size.width) {
        canvas.drawLine(
          Offset(halfX, size.height - 4),
          Offset(halfX, size.height),
          minorPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RulerPainter oldDelegate) =>
      oldDelegate.total != total ||
      oldDelegate.pixelsPerSecond != pixelsPerSecond ||
      oldDelegate.leadingPad != leadingPad;
}

class _WaveformPainter extends CustomPainter {
  final Color color;
  final int seed;

  _WaveformPainter({required this.color, required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final rng = math.Random(seed);
    const gap = 5.0;
    final midY = size.height / 2;
    for (double x = 6; x < size.width - 6; x += gap) {
      final h = (0.18 + rng.nextDouble() * 0.60) * size.height;
      canvas.drawLine(
        Offset(x, midY - h / 2),
        Offset(x, midY + h / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.seed != seed;
}
