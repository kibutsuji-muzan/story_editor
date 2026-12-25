import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/config.dart';
import '../../core/models/editor_extensions.dart';
import '../../core/models/media_source.dart';
import '../../document/story_document.dart';
import '../../editor/story_canvas.dart';
import '../../editor/story_editor.dart';
import '../../features/filters/filter_pipeline.dart';
import '../../features/effects/effects_engine.dart';
import '../../plugins/plugin_registry.dart';
import '../../events/event_bus.dart';
import '../export/export_settings_sheet.dart';
import '../stories/emoji_burst_overlay.dart';
import '../stories/interactive_story_layer.dart';
import '../stories/owner_insights_sheet.dart';
import '../stories/stories_home_screen.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';

/// Fullscreen compiled Story View with toggleable [StoryViewMode.viewer]
/// (interactive widgets) and [StoryViewMode.owner] (activity/insights dock).
class StoryPreviewScreen extends StatefulWidget {
  final StoryEditorController controller;
  final String? activeFilterId;
  final String? activeEffectId;
  final bool animateProgress;
  final StoryViewMode initialMode;
  final StoryOwnerInsights? insights;
  final Future<String?> Function()? onExportSnapshot;
  final ValueChanged<StoryWidgetInteraction>? onWidgetInteraction;
  final PluginRegistry? pluginRegistry;
  final StoryExporter? exporter;
  final StoryEditorBuilders? builders;

  const StoryPreviewScreen({
    super.key,
    required this.controller,
    this.activeFilterId,
    this.activeEffectId,
    this.animateProgress = true,
    this.initialMode = StoryViewMode.viewer,
    this.insights,
    this.onExportSnapshot,
    this.onWidgetInteraction,
    this.pluginRegistry,
    this.exporter,
    this.builders,
  });

  @override
  State<StoryPreviewScreen> createState() => _StoryPreviewScreenState();
}

class _StoryPreviewScreenState extends State<StoryPreviewScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey _captureKey = GlobalKey();
  final EmojiBurstController _burst = EmojiBurstController();
  late AnimationController _progressController;
  late StoryViewMode _mode = widget.initialMode;
  bool _isPaused = false;
  bool _showPauseBadge = false;
  bool _exporting = false;
  String? _interactionToast;
  Timer? _toastTimer;
  int _sessionReactions = 0;
  int _sessionReplies = 0;
  final Map<String, StoryWidgetResponse> _sessionResponses = {};

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
    if (widget.animateProgress) {
      _progressController.forward();
      _progressController.addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _progressController.forward(from: 0.0);
        }
      });
    }
    EventBus.global.emit(ExportEvent(status: 'preview_started'));
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _burst.dispose();
    _progressController.dispose();
    super.dispose();
  }

  void _setPausedForWidget(bool paused) {
    if (!mounted) return;
    if (paused) {
      _progressController.stop();
    } else if (!_isPaused && widget.animateProgress) {
      _progressController.forward();
    }
  }

  StoryOwnerInsights _effectiveInsights() {
    if (widget.insights != null) return widget.insights!;
    return StoryOwnerInsights(
      viewCount: _sessionReactions + _sessionReplies + _sessionResponses.length,
      reactionCount: _sessionReactions,
      replyCount: _sessionReplies,
      widgetResponses: _sessionResponses.values.toList(),
    );
  }

  Future<void> _openOwnerInsights() async {
    _setPausedForWidget(true);
    try {
      final insights = _effectiveInsights();
      final customBuilder = widget.builders?.ownerInsightsBuilder ??
          StoryEditorConfig.of(context, listen: false)
              .builders
              ?.ownerInsightsBuilder;
      if (customBuilder != null) {
        await showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (sheetCtx) => customBuilder(sheetCtx, insights),
        );
      } else {
        await StoryOwnerInsightsSheet.show(
          context,
          insights: insights,
        );
      }
    } finally {
      _setPausedForWidget(false);
    }
  }

  void _handleWidgetInteraction(StoryWidgetInteraction event) {
    widget.onWidgetInteraction?.call(event);
    switch (event.widgetType) {
      case 'polls':
        final opt = event.payload['optionLabel']?.toString() ?? '';
        _sessionResponses[event.layerId] = StoryWidgetResponse(
          layerId: event.layerId,
          widgetType: 'polls',
          title: 'Poll',
          summary: '1 vote',
          entries: [
            StoryResponseEntry(label: opt, value: '100%', fraction: 1.0),
          ],
        );
      case 'question':
        _sessionReplies++;
        final ans = event.payload['answer']?.toString() ?? '';
        final existing = _sessionResponses[event.layerId];
        _sessionResponses[event.layerId] = StoryWidgetResponse(
          layerId: event.layerId,
          widgetType: 'question',
          title: 'Question',
          summary: '${(existing?.entries.length ?? 0) + 1} reply',
          entries: [
            ...?existing?.entries,
            StoryResponseEntry(label: ans),
          ],
        );
      case 'emoji_slider':
        final val = ((event.payload['value'] as num?)?.toDouble() ?? 0.0)
            .clamp(0.0, 1.0);
        final emoji = event.payload['emoji']?.toString() ?? '🔥';
        _sessionReactions++;
        _sessionResponses[event.layerId] = StoryWidgetResponse(
          layerId: event.layerId,
          widgetType: 'emoji_slider',
          title: '$emoji Slider',
          summary: '${(val * 100).round()}%',
          entries: [
            StoryResponseEntry(
              label: 'Response',
              value: '${(val * 100).round()}%',
              fraction: val,
            ),
          ],
        );
      case 'reaction':
        _sessionReactions++;
        final emoji = event.payload['emoji']?.toString() ?? '🔥';
        final prevCount =
            (_sessionResponses[event.layerId]?.entries.firstOrNull?.value ??
                '0');
        final count = (int.tryParse(prevCount) ?? 0) + 1;
        _sessionResponses[event.layerId] = StoryWidgetResponse(
          layerId: event.layerId,
          widgetType: 'reaction',
          title: '$emoji Reaction',
          summary: '$count taps',
          entries: [
            StoryResponseEntry(label: emoji, value: '$count'),
          ],
        );
    }
    final label = switch (event.widgetType) {
      'polls' => 'Voted: ${event.payload['optionLabel'] ?? ''}',
      'question' => 'Answer sent',
      'emoji_slider' => 'Sent ${((event.payload['value'] as num?)?.toDouble() ?? 0) * 100 ~/ 1}%',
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

  void _togglePause() {
    HapticFeedback.selectionClick();
    setState(() {
      _isPaused = !_isPaused;
      _showPauseBadge = true;
      if (_isPaused) {
        _progressController.stop();
      } else {
        _progressController.forward();
      }
    });
    Future.delayed(const Duration(milliseconds: 550), () {
      if (mounted && !_isPaused) setState(() => _showPauseBadge = false);
    });
  }

  Future<void> _exportAsImage() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    String message = 'Rendered story snapshot ready.';
    try {
      final activeExporter = widget.exporter ??
          StoryEditorConfig.of(context, listen: false).exporter;
      if (activeExporter != null) {
        final result = await activeExporter.exportStory(
          controller: widget.controller,
          options: const StoryExportOptions(format: 'PNG'),
          filterId: widget.activeFilterId,
          effectId: widget.activeEffectId,
        );
        message = result.success
            ? 'Exported via custom exporter:\n${result.outputPath ?? 'done'}'
            : 'Export failed: ${result.errorMessage ?? 'unknown error'}';
      } else if (widget.onExportSnapshot != null) {
        final saved = await widget.onExportSnapshot!();
        if (saved != null) message = 'Saved PNG locally:\n$saved';
      } else {
        final boundary = _captureKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary != null) {
          final image = await boundary.toImage(pixelRatio: 2.0);
          final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          if (byteData != null) {
            final dir = await getApplicationDocumentsDirectory();
            final file = File(
              '${dir.path}/story_${DateTime.now().millisecondsSinceEpoch}.png',
            );
            await file.writeAsBytes(byteData.buffer.asUint8List());
            message = 'Saved PNG locally:\n${file.path}';
          }
        }
      }
    } catch (e) {
      message = 'Snapshot fallback (platform IO unavailable): $e';
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
    if (!mounted) return;
    EventBus.global.emit(ExportEvent(status: 'completed', progress: 1.0));
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: StoryDesignTokens.carbon,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: StoryDesignTokens.success.withValues(alpha: 0.35),
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: StoryDesignTokens.success.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.check, color: StoryDesignTokens.success, size: 18),
            ),
            const SizedBox(width: 12),
            Text(
              'Story Exported!',
              style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600),
            ),
          ],
        ),
        content: Text(
          message,
          style: StoryDesignTokens.uiStyle(
            13,
            color: StoryDesignTokens.inkSecondary,
            weight: FontWeight.w400,
            height: 1.45,
          ),
        ),
        actions: [
          GlassPillButton(
            label: 'Great!',
            primary: true,
            height: 40,
            onPressed: () => Navigator.pop(dialogCtx),
          ),
        ],
      ),
    );
  }

  void _exportAsJson() {
    final doc = StoryDocument(
      id: 'export_${DateTime.now().millisecondsSinceEpoch}',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      filterId: widget.activeFilterId,
      effectId: widget.activeEffectId,
      elements: widget.controller.layers.map((l) => l.toJson()).toList(),
    );
    final jsonStr = const JsonEncoder.withIndent('  ').convert(doc.toJson());

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: StoryDesignTokens.carbon,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: StoryDesignTokens.hairlineSide(0.12),
        ),
        title: Text(
          'Story Document JSON',
          style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600),
        ),
        content: Container(
          width: double.maxFinite,
          height: 280,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0A0D),
            borderRadius: BorderRadius.circular(14),
            border: StoryDesignTokens.hairlineBorder(0.08),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              jsonStr,
              style: StoryDesignTokens.monoStyle(
                11,
                color: StoryDesignTokens.success,
                height: 1.5,
              ),
            ),
          ),
        ),
        actions: [
          GlassPillButton(
            label: 'Copy JSON',
            height: 40,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: jsonStr));
              ScaffoldMessenger.of(dialogCtx).showSnackBar(
                const SnackBar(content: Text('Story JSON copied')),
              );
            },
          ),
          GlassPillButton(
            label: 'Close',
            primary: true,
            height: 40,
            onPressed: () => Navigator.pop(dialogCtx),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final filter = widget.activeFilterId != null
        ? FilterPipeline.instance.getFilter(widget.activeFilterId!)
        : null;
    final effect = widget.activeEffectId != null
        ? EffectsEngine.instance.getEffect(widget.activeEffectId!)
        : null;

    final bg = widget.controller.state.background;
    final useInteractiveOverlay = bg == null || bg.type == MediaType.image;
    Widget backgroundView;
    if (bg != null && bg.type == MediaType.image) {
      backgroundView = switch (bg) {
        FileMediaSource f => Image.file(f.file, fit: BoxFit.cover),
        NetworkMediaSource n => Image.network(n.url, fit: BoxFit.cover),
        AssetMediaSource a => Image.asset(a.path, fit: BoxFit.cover),
        MemoryMediaSource m => Image.memory(m.bytes, fit: BoxFit.cover),
        _ => const ColoredBox(color: StoryDesignTokens.obsidian),
      };
    } else if (bg == null) {
      backgroundView = const ColoredBox(color: StoryDesignTokens.obsidian);
    } else {
      backgroundView = StoryCanvasReadOnly(controller: widget.controller);
    }
    if (filter != null) {
      backgroundView = filter.applyWithIntensity(
        backgroundView,
        widget.controller.filterIntensity,
      );
    }
    if (effect != null) {
      backgroundView = effect.apply(context, backgroundView);
    }

    final layers = widget.controller.layers;

    return Scaffold(
      backgroundColor: StoryDesignTokens.obsidian,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Compiled canvas (background + filter/effect + live interactive widgets)
          Positioned.fill(
            child: RepaintBoundary(
              key: _captureKey,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _togglePause,
                    child: backgroundView,
                  ),
                  if (useInteractiveOverlay && layers.isNotEmpty)
                    IgnorePointer(
                      ignoring: _mode == StoryViewMode.owner,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (final layer in layers)
                            InteractiveStoryLayer(
                              layer: layer,
                              pluginRegistry: widget.pluginRegistry,
                              onPauseChanged: _setPausedForWidget,
                              onEmojiBurst: _burst.spawn,
                              onInteraction: _handleWidgetInteraction,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Bottom-to-half-screen fading emoji burst overlay
          Positioned.fill(
            child: EmojiBurstOverlay(controller: _burst),
          ),

          // Animated play/pause state indicator
          Center(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _showPauseBadge ? 1.0 : 0.0,
                duration: StoryDesignTokens.motionMicro,
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: StoryDesignTokens.glassStrong,
                    shape: BoxShape.circle,
                    border: StoryDesignTokens.hairlineBorder(0.18),
                  ),
                  child: Icon(
                    _isPaused ? LucideIcons.pause : LucideIcons.play,
                    color: StoryDesignTokens.inkPrimary,
                    size: 30,
                  ),
                ),
              ),
            ),
          ),

          // Transient interaction feedback pill
          if (_interactionToast != null)
            Positioned(
              bottom: padding.bottom + 114,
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

            // Top segmented playback progress & header
            Positioned(
              top: padding.top + 10,
              left: 16,
              right: 16,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _progressController,
                    builder: (context, _) {
                      return Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: _progressController.value,
                                backgroundColor: Colors.white.withValues(alpha: 0.28),
                                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                                minHeight: 2.5,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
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
                          border: Border.all(color: StoryDesignTokens.azure, width: 1.8),
                        ),
                        child: CircleAvatar(
                          backgroundColor: StoryDesignTokens.graphite,
                          child: Icon(LucideIcons.user,
                              color: StoryDesignTokens.inkPrimary, size: 16),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your Story',
                            style: StoryDesignTokens.uiStyle(14, weight: FontWeight.w600),
                          ),
                          Text(
                            'Just now · 1080×1920',
                            style: StoryDesignTokens.monoStyle(
                              10.5,
                              color: StoryDesignTokens.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Compact Viewer | Owner mode toggle
                      Container(
                        height: 34,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: StoryDesignTokens.glassStrong,
                          borderRadius: BorderRadius.circular(
                            StoryDesignTokens.radiusPill,
                          ),
                          border: StoryDesignTokens.hairlineBorder(0.14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _modeChip('Viewer', StoryViewMode.viewer),
                            _modeChip('Owner', StoryViewMode.owner),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GlassCircleButton(
                        icon: LucideIcons.settings,
                        tooltip: 'Export Settings',
                        size: 36,
                        iconSize: 16,
                        onPressed: () => ExportSettingsSheet.show(
                          context,
                          onExport: (options) {
                            if (options.exportAsProjectOnly) {
                              _exportAsJson();
                            } else {
                              _exportAsImage();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      GlassCircleButton(
                        icon: LucideIcons.x,
                        tooltip: 'Close',
                        size: 36,
                        iconSize: 16,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Bottom dock: Owner activity bar OR Save / JSON / Share pills
            Positioned(
              bottom: padding.bottom + 16,
              left: 16,
              right: 16,
              child: _mode == StoryViewMode.owner
                  ? StoryOwnerDock(
                      insights: _effectiveInsights(),
                      onOpenInsights: _openOwnerInsights,
                      onSave: _exportAsImage,
                      onShare: _exportAsImage,
                    )
                  : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: StoryDesignTokens.glassStrong,
                      borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                      border: StoryDesignTokens.hairlineBorder(0.14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: StoryDesignTokens.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'READY · PNG / MP4',
                          style: StoryDesignTokens.monoStyle(
                            10,
                            color: StoryDesignTokens.inkPrimary,
                            weight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: GlassPillButton(
                          label: 'Save',
                          icon: LucideIcons.download,
                          height: 48,
                          onPressed: _exportAsImage,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GlassPillButton(
                          label: 'JSON',
                          icon: LucideIcons.code,
                          mono: true,
                          height: 48,
                          onPressed: _exportAsJson,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GlassPillButton(
                          label: 'Share',
                          icon: LucideIcons.send,
                          primary: true,
                          height: 48,
                          onPressed: _exportAsImage,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
    );
  }

  Widget _modeChip(String label, StoryViewMode target) {
    final active = _mode == target;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_mode == target) return;
        HapticFeedback.selectionClick();
        setState(() => _mode = target);
      },
      child: AnimatedContainer(
        duration: StoryDesignTokens.motionMicro,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: StoryDesignTokens.uiStyle(
            11,
            color: active
                ? StoryDesignTokens.obsidian
                : StoryDesignTokens.inkSecondary,
            weight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Read-only version of Story Canvas for Preview mode.
class StoryCanvasReadOnly extends StatelessWidget {
  final StoryEditorController controller;

  const StoryCanvasReadOnly({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return StoryEditorScope(
      notifier: controller,
      child: const StoryCanvas(pluginRegistry: null, readOnly: true),
    );
  }
}
