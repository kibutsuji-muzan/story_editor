import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/media_source.dart';
import '../../features/effects/effects_engine.dart';
import '../../features/filters/filter_pipeline.dart';
import '../../features/location/location_layer.dart';
import '../../plugins/plugin_registry.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import 'emoji_burst_overlay.dart';
import 'interactive_story_layer.dart';
import 'owner_insights_sheet.dart';
import 'stories_home_screen.dart';

/// Multi-segment Story Viewer supporting both consumer ([StoryViewMode.viewer])
/// and author/poster ([StoryViewMode.owner]) modes with compiled backgrounds,
/// filters/effects, live interactive widgets, and host-supplied insights.
class StoryViewerScreen extends StatefulWidget {
  final StoryFeedItem story;
  final StoryViewMode mode;
  final StoryOwnerInsights? insights;
  final VoidCallback? onComplete;
  final ValueChanged<String>? onReply;
  final VoidCallback? onReaction;
  final ValueChanged<StoryWidgetInteraction>? onWidgetInteraction;
  final ValueChanged<String>? onLinkTap;
  final ValueChanged<LocationLayer>? onLocationTap;
  final VoidCallback? onAddMore;
  final VoidCallback? onSaveSegment;
  final VoidCallback? onShareSegment;
  final VoidCallback? onDeleteSegment;
  final PluginRegistry? pluginRegistry;
  final bool showReplyBar;

  const StoryViewerScreen({
    super.key,
    required this.story,
    this.mode = StoryViewMode.viewer,
    this.insights,
    this.onComplete,
    this.onReply,
    this.onReaction,
    this.onWidgetInteraction,
    this.onLinkTap,
    this.onLocationTap,
    this.onAddMore,
    this.onSaveSegment,
    this.onShareSegment,
    this.onDeleteSegment,
    this.pluginRegistry,
    this.showReplyBar = true,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _replyCtrl = TextEditingController();
  final EmojiBurstController _burst = EmojiBurstController();
  late final AnimationController _progress;
  int _index = 0;
  bool _muted = false;
  bool _paused = false;
  int _pauseLocks = 0;
  String? _interactionToast;
  Timer? _toastTimer;

  List<StorySegmentItem> get _segments => widget.story.segments.isNotEmpty
      ? widget.story.segments
      : const [StorySegmentItem(id: 'empty', title: 'Story')];

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(
      vsync: this,
      duration: _segments.first.duration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _next();
      });
    _progress.forward();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _burst.dispose();
    _progress.dispose();
    _replyCtrl.dispose();
    super.dispose();
  }

  void _goTo(int target) {
    if (target < 0) {
      _progress.forward(from: 0);
      return;
    }
    if (target >= _segments.length) {
      if (widget.onComplete != null) {
        widget.onComplete!();
      } else {
        Navigator.of(context).maybePop();
      }
      return;
    }
    setState(() => _index = target);
    _progress
      ..duration = _segments[target].duration
      ..forward(from: 0);
  }

  void _next() => _goTo(_index + 1);
  void _prev() => _goTo(_index - 1);

  void _setPaused(bool p) {
    if (p) {
      _pauseLocks++;
    } else {
      _pauseLocks = (_pauseLocks - 1).clamp(0, 10);
    }
    final shouldPause = _pauseLocks > 0;
    if (_paused == shouldPause) return;
    setState(() => _paused = shouldPause);
    if (shouldPause) {
      _progress.stop();
    } else {
      _progress.forward();
    }
  }

  void _handleInteraction(StoryWidgetInteraction event) {
    widget.onWidgetInteraction?.call(event);
    final label = switch (event.widgetType) {
      'polls' => 'Voted: ${event.payload['optionLabel'] ?? ''}',
      'question' => 'Answer sent',
      'countdown' =>
        (event.payload['reminded'] == true) ? 'Reminder on' : 'Reminder off',
      'link' => 'Link opened',
      'location' => 'Location copied',
      _ => null,
    };
    if (label == null || !mounted) return;
    _toastTimer?.cancel();
    setState(() => _interactionToast = label);
    _toastTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _interactionToast = null);
    });
  }

  Widget _buildSegmentBackground(BuildContext context, StorySegmentItem seg) {
    final bg = seg.background;
    Widget content;
    if (bg != null && bg.type == MediaType.image) {
      content = switch (bg) {
        FileMediaSource f => Image.file(f.file, fit: BoxFit.cover),
        NetworkMediaSource n => Image.network(n.url, fit: BoxFit.cover),
        AssetMediaSource a => Image.asset(a.path, fit: BoxFit.cover),
        MemoryMediaSource m => Image.memory(m.bytes, fit: BoxFit.cover),
        _ => const SizedBox.shrink(),
      };
    } else if (seg.mediaUrl != null && seg.mediaUrl!.isNotEmpty) {
      content = Image.network(
        seg.mediaUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: seg.placeholderGradient,
            ),
          ),
        ),
      );
    } else {
      content = DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: seg.placeholderGradient,
          ),
        ),
        child: seg.layers == null && seg.title.isNotEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    seg.title,
                    textAlign: TextAlign.center,
                    style: StoryDesignTokens.uiStyle(
                      40,
                      weight: FontWeight.w800,
                      letterSpacing: -1.0,
                      height: 1.02,
                    ),
                  ),
                ),
              )
            : null,
      );
    }

    if (seg.filterId != null) {
      final filter = FilterPipeline.instance.getFilter(seg.filterId!);
      if (filter != null) content = filter.apply(content);
    }
    if (seg.effectId != null) {
      final effect = EffectsEngine.instance.getEffect(seg.effectId!);
      if (effect != null) content = effect.apply(context, content);
    }
    return content;
  }

  Future<void> _openOwnerInsights() async {
    _setPaused(true);
    try {
      await StoryOwnerInsightsSheet.show(
        context,
        insights: widget.insights ?? const StoryOwnerInsights(),
        onDelete: widget.onDeleteSegment,
      );
    } finally {
      _setPaused(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seg = _segments[_index];
    final padding = MediaQuery.paddingOf(context);
    final layers = seg.layers ?? const [];
    final isOwner = widget.mode == StoryViewMode.owner;

    return Scaffold(
      backgroundColor: StoryDesignTokens.obsidian,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background + tap-to-navigate / long-press-to-pause / swipe-up insights
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPressStart: (_) => _setPaused(true),
            onLongPressEnd: (_) => _setPaused(false),
            onVerticalDragEnd: (details) {
              final vy = details.primaryVelocity ?? 0;
              if (vy > 450) {
                Navigator.of(context).maybePop();
              } else if (isOwner && vy < -450) {
                _openOwnerInsights();
              }
            },
            onTapUp: (details) {
              final w = MediaQuery.sizeOf(context).width;
              if (details.localPosition.dx < w * 0.32) {
                _prev();
              } else {
                _next();
              }
            },
            child: AnimatedSwitcher(
              duration: StoryDesignTokens.motionStandard,
              child: KeyedSubtree(
                key: ValueKey(seg.id),
                child: SizedBox.expand(
                  child: _buildSegmentBackground(context, seg),
                ),
              ),
            ),
          ),

          // Compiled widget layers (interactive in viewer mode, preview in owner mode)
          if (layers.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                ignoring: isOwner,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (final layer in layers)
                      InteractiveStoryLayer(
                        layer: layer,
                        pluginRegistry: widget.pluginRegistry,
                        onPauseChanged: _setPaused,
                        onEmojiBurst: _burst.spawn,
                        onInteraction: _handleInteraction,
                        onLinkTap: widget.onLinkTap,
                        onLocationTap: widget.onLocationTap,
                      ),
                  ],
                ),
              ),
            ),

          // Bottom-to-half-screen fading emoji burst overlay
          Positioned.fill(
            child: EmojiBurstOverlay(controller: _burst),
          ),

          // Subtle transient interaction confirmation pill
          if (_interactionToast != null)
            Positioned(
              bottom: padding.bottom + (widget.showReplyBar ? 74 : 24),
              left: 0,
              right: 0,
              child: Center(
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: StoryDesignTokens.glassStrong,
                      borderRadius:
                          BorderRadius.circular(StoryDesignTokens.radiusPill),
                      border: StoryDesignTokens.hairlineBorder(0.14),
                    ),
                    child: Text(
                      _interactionToast!,
                      style: StoryDesignTokens.uiStyle(
                        12,
                        color: StoryDesignTokens.inkPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Top segmented progress + author header
          Positioned(
            top: padding.top + 10,
            left: 16,
            right: 16,
            child: Column(
              children: [
                AnimatedBuilder(
                  animation: _progress,
                  builder: (_, _) => Row(
                    children: [
                      for (int i = 0; i < _segments.length; i++) ...[
                        if (i > 0) const SizedBox(width: 5),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: i < _index
                                  ? 1.0
                                  : i == _index
                                      ? _progress.value
                                      : 0.0,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.28),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                              minHeight: 2.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: StoryDesignTokens.azure,
                          width: 1.8,
                        ),
                      ),
                      child: const CircleAvatar(
                        backgroundColor: StoryDesignTokens.graphite,
                        child: Icon(
                          LucideIcons.user,
                          size: 16,
                          color: StoryDesignTokens.inkPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.story.authorName,
                          style: StoryDesignTokens.uiStyle(
                            14,
                            weight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${_index + 1} of ${_segments.length}',
                          style: StoryDesignTokens.monoStyle(
                            10,
                            color: StoryDesignTokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    GlassCircleButton(
                      icon: _muted ? LucideIcons.volumeX : LucideIcons.volume2,
                      tooltip: _muted ? 'Unmute' : 'Mute',
                      size: 36,
                      iconSize: 16,
                      onPressed: () => setState(() => _muted = !_muted),
                    ),
                    const SizedBox(width: 8),
                    GlassCircleButton(
                      icon: LucideIcons.x,
                      tooltip: 'Close',
                      size: 36,
                      iconSize: 16,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Bottom dock: owner insights bar OR consumer reply/reaction bar
          if (isOwner)
            Positioned(
              bottom: padding.bottom + 14,
              left: 16,
              right: 16,
              child: StoryOwnerDock(
                insights: widget.insights ?? const StoryOwnerInsights(),
                onOpenInsights: _openOwnerInsights,
                onAddMore: widget.onAddMore,
                onSave: widget.onSaveSegment,
                onShare: widget.onShareSegment,
                onDelete: widget.onDeleteSegment,
              ),
            )
          else if (widget.showReplyBar)
            Positioned(
              bottom: padding.bottom + 14,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: StoryDesignTokens.glassStrong,
                        borderRadius: BorderRadius.circular(
                          StoryDesignTokens.radiusPill,
                        ),
                        border: StoryDesignTokens.hairlineBorder(0.18),
                      ),
                      child: TextField(
                        controller: _replyCtrl,
                        style: StoryDesignTokens.uiStyle(
                          13.5,
                          weight: FontWeight.w400,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isCollapsed: true,
                          hintText: 'Send message…',
                          hintStyle: StoryDesignTokens.uiStyle(
                            13.5,
                            color: StoryDesignTokens.inkSecondary,
                            weight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GlassCircleButton(
                    icon: LucideIcons.heart,
                    tooltip: 'React',
                    size: 44,
                    onPressed:
                        widget.onReaction ?? () => HapticFeedback.lightImpact(),
                  ),
                  const SizedBox(width: 8),
                  GlassCircleButton(
                    icon: LucideIcons.send,
                    tooltip: 'Send reply',
                    size: 44,
                    iconColor: StoryDesignTokens.inkPrimary,
                    backgroundColor: StoryDesignTokens.azure,
                    borderColor: StoryDesignTokens.azure,
                    onPressed: () {
                      final msg = _replyCtrl.text.trim();
                      if (msg.isEmpty) return;
                      widget.onReply?.call(msg);
                      _replyCtrl.clear();
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
