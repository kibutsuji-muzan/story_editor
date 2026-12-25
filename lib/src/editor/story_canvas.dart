import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';
import 'package:path_provider/path_provider.dart';
import '../core/controllers/story_editor_controller.dart';
import '../core/models/config.dart';
import '../core/models/editor_layer.dart';
import '../core/models/editor_state.dart';
import '../core/models/media_source.dart';
import '../features/effects/effects_engine.dart';
import '../features/filters/filter_pipeline.dart';
import '../layers/renderers/layer_renderer.dart';
import '../layers/widgets/layer_frame.dart';
import '../plugins/plugin_registry.dart';
import '../themes/story_design_tokens.dart';
import '../ui/safe_zones_overlay.dart';
import '../widgets/hud_primitives.dart';
import 'story_editor.dart';

class StoryCanvas extends StatefulWidget {
  final PluginRegistry? pluginRegistry;
  final bool readOnly;
  final VoidCallback? onTapEmpty;

  const StoryCanvas({
    super.key,
    this.pluginRegistry,
    this.readOnly = false,
    this.onTapEmpty,
  });

  @override
  State<StoryCanvas> createState() => _StoryCanvasState();
}

class _StoryCanvasState extends State<StoryCanvas> {
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  MediaSource? _currentSource;
  File? _tempVideoFile;
  String? _effectBadgeLabel;
  Timer? _effectBadgeTimer;
  Offset? _pointerDownPos;
  final Set<int> _activePointers = {};
  int? _activePointerId;
  bool _isWiping = false;
  double _wipeDx = 0.0;
  ({bool isFilter, String id, String name})? _previewLook;
  int _previewStep = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = StoryEditorScope.of(context);
    final state = controller.state;
    final source = state.background;

    if (source != null && source.type == MediaType.video) {
      if (_videoController == null || !_isSameSource(_currentSource, source)) {
        _disposeVideo();
        _currentSource = source;
        _initializeVideo(source);
      }
    } else {
      _disposeVideo();
      _currentSource = null;
    }
  }

  bool _isSameSource(MediaSource? a, MediaSource? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    if (a.runtimeType != b.runtimeType) return false;

    if (a is FileMediaSource && b is FileMediaSource) {
      return a.file.path == b.file.path;
    }
    if (a is MemoryMediaSource && b is MemoryMediaSource) {
      return identical(a.bytes, b.bytes);
    }
    if (a is NetworkMediaSource && b is NetworkMediaSource) {
      return a.url == b.url;
    }
    if (a is AssetMediaSource && b is AssetMediaSource) {
      return a.path == b.path;
    }
    return false;
  }

  void _initializeVideo(MediaSource source) async {
    VideoPlayerController? controller;

    if (source is FileMediaSource) {
      controller = VideoPlayerController.file(source.file);
    } else if (source is NetworkMediaSource) {
      controller = VideoPlayerController.networkUrl(Uri.parse(source.url));
    } else if (source is AssetMediaSource) {
      final isPackageAsset = source.path == 'assets/img.jpg';
      controller = VideoPlayerController.asset(
        source.path,
        package: isPackageAsset ? 'story_editor' : null,
      );
    } else if (source is MemoryMediaSource) {
      try {
        final tempDir = await getTemporaryDirectory();
        final tempFile = File(
          '${tempDir.path}/temp_video_${DateTime.now().microsecondsSinceEpoch}.mp4',
        );
        await tempFile.writeAsBytes(source.bytes);
        _tempVideoFile = tempFile;
        controller = VideoPlayerController.file(tempFile);
      } catch (e) {
        debugPrint('Error writing memory video to temp file: $e');
        return;
      }
    }

    if (controller == null) return;

    if (!mounted || _currentSource != source) {
      controller.dispose();
      return;
    }

    _videoController = controller;

    try {
      await controller.initialize();
      if (mounted && _videoController == controller) {
        setState(() {
          _isVideoInitialized = true;
        });
        await controller.setLooping(true);
        await controller.play();
      } else {
        controller.dispose();
      }
    } catch (e) {
      debugPrint('Error initializing video player: $e');
    }
  }

  void _disposeVideo() {
    _videoController?.pause();
    _videoController?.dispose();
    _videoController = null;
    _isVideoInitialized = false;

    final tempFile = _tempVideoFile;
    if (tempFile != null) {
      _tempVideoFile = null;
      tempFile.exists().then((exists) {
        if (exists) {
          tempFile.delete().catchError((Object e) {
            debugPrint('Failed to delete temp video file: $e');
            return tempFile;
          });
        }
      });
    }
  }

  Widget _buildBackgroundVideo() {
    if (_videoController == null || !_isVideoInitialized) {
      return const SizedBox.shrink();
    }
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: _videoController!.value.size.width,
          height: _videoController!.value.size.height,
          child: VideoPlayer(_videoController!),
        ),
      ),
    );
  }

  Widget _buildBackgroundImage(MediaSource source) {
    Widget imageWidget = const SizedBox.shrink();

    if (source is NetworkMediaSource) {
      if (source.url.startsWith('gradient://')) {
        final rawStops = source.url.substring('gradient://'.length).split(',');
        final colors = <Color>[];
        for (final s in rawStops) {
          final parsed = int.tryParse(s.trim(), radix: 16);
          if (parsed != null) colors.add(Color(parsed));
        }
        imageWidget = DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors.length >= 2
                  ? colors
                  : const [StoryDesignTokens.obsidian, StoryDesignTokens.graphite],
            ),
          ),
        );
      } else {
        imageWidget = Image.network(source.url, fit: BoxFit.cover, gaplessPlayback: true);
      }
    } else if (source is AssetMediaSource) {
      imageWidget = Image.asset(source.path, fit: BoxFit.cover, gaplessPlayback: true);
    } else if (source is FileMediaSource) {
      imageWidget = Image.file(source.file, fit: BoxFit.cover, gaplessPlayback: true);
    } else if (source is MemoryMediaSource) {
      imageWidget = Image.memory(source.bytes, fit: BoxFit.cover, gaplessPlayback: true);
    }

    return SizedBox.expand(child: imageWidget);
  }

  List<Widget> _buildLayerStack(
    BuildContext context,
    EditorState state,
    String? editingLayerId,
  ) {
    final wrapper = StoryEditorConfig.of(context).builders?.layerWrapperBuilder;
    return state.layers.map((layer) {
      final rawRendered = LayerRenderer.render(
        layer,
        registry: widget.pluginRegistry,
      );
      final rendered = wrapper != null
          ? wrapper(context, layer, rawRendered)
          : rawRendered;
      if (layer.type == LayerType.drawing) {
        return Positioned.fill(
          key: ValueKey(layer.id),
          child: IgnorePointer(child: rendered),
        );
      }
      final isBeingEdited = editingLayerId != null && editingLayerId == layer.id;
      final frame = LayerFrame(
        key: ValueKey(layer.id),
        layer: layer,
        readOnly: widget.readOnly,
        child: rendered,
      );
      if (!isBeingEdited) return frame;
      // Keep the Hero target in the tree while hiding its ghost behind transparent overlays.
      return IgnorePointer(
        key: ValueKey('${layer.id}_hidden'),
        child: Opacity(opacity: 0.0, child: frame),
      );
    }).toList();
  }

  void _showEffectBadge(String label) {
    _effectBadgeTimer?.cancel();
    setState(() => _effectBadgeLabel = label);
    _effectBadgeTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted && !_isWiping) setState(() => _effectBadgeLabel = null);
    });
  }

  void _cancelWipe() {
    _pointerDownPos = null;
    if (_isWiping || _wipeDx != 0.0 || _previewLook != null) {
      setState(() {
        _isWiping = false;
        _wipeDx = 0.0;
        _previewLook = null;
        _previewStep = 0;
        _effectBadgeLabel = null;
      });
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    _activePointers.add(event.pointer);
    // Multi-touch (pinch-scale / rotate) always cancels single-finger swipe.
    if (_activePointers.length > 1) {
      _activePointerId = null;
      _cancelWipe();
      return;
    }
    _activePointerId = event.pointer;
    _pointerDownPos = event.position;
    _wipeDx = 0.0;
    _isWiping = false;
    _previewLook = null;
    _previewStep = 0;
  }

  void _handlePointerMove(PointerMoveEvent event, StoryEditorController controller) {
    if (_activePointers.length > 1 ||
        event.pointer != _activePointerId ||
        _pointerDownPos == null ||
        controller.trashCan.isDragging ||
        controller.isOverlayActive) {
      return;
    }
    final delta = event.position - _pointerDownPos!;
    if (!_isWiping) {
      // Hysteresis: wait for clear horizontal intent so LayerFrame drags/vertical gestures win.
      if (delta.dx.abs() < 14 || delta.dx.abs() <= delta.dy.abs() * 1.25) return;
      _isWiping = true;
    }
    final step = delta.dx < 0 ? 1 : -1;
    final peek = controller.peekSwipeLook(step);
    setState(() {
      _wipeDx = delta.dx;
      _previewStep = step;
      _previewLook = peek;
      _effectBadgeLabel = peek.name;
    });
  }

  void _handlePointerUp(PointerUpEvent event, StoryEditorController controller) {
    final wasMultiTouch = _activePointers.length > 1;
    _activePointers.remove(event.pointer);
    if (wasMultiTouch || event.pointer != _activePointerId) {
      if (_activePointers.isEmpty) _activePointerId = null;
      return;
    }
    final start = _pointerDownPos;
    final wasWiping = _isWiping;
    final step = _previewStep;
    _activePointerId = null;
    _pointerDownPos = null;
    _isWiping = false;

    if (start == null || controller.trashCan.isDragging || controller.isOverlayActive) {
      if (wasWiping && mounted) {
        setState(() {
          _wipeDx = 0.0;
          _previewLook = null;
        });
      }
      return;
    }
    final delta = event.position - start;
    final committed = delta.dx.abs() >= 42 && delta.dx.abs() > delta.dy.abs() * 1.25;
    if (committed) {
      final chosenStep = wasWiping && step != 0 ? step : (delta.dx < 0 ? 1 : -1);
      final next = controller.cycleSwipeLook(chosenStep);
      HapticFeedback.selectionClick();
      if (mounted) {
        setState(() {
          _wipeDx = 0.0;
          _previewLook = null;
        });
        _showEffectBadge(next.name);
      }
    } else if (wasWiping && mounted) {
      setState(() {
        _wipeDx = 0.0;
        _previewLook = null;
        _effectBadgeLabel = null;
      });
    }
  }

  @override
  void dispose() {
    _effectBadgeTimer?.cancel();
    _disposeVideo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = StoryEditorScope.of(context);
    final state = controller.state;
    final activeFilter = controller.activeFilterId != null
        ? FilterPipeline.instance.getFilter(controller.activeFilterId!)
        : null;
    final activeEffect = controller.activeEffectId != null
        ? EffectsEngine.instance.getEffect(controller.activeEffectId!)
        : null;

    Widget rawBackground = const SizedBox.shrink();
    if (state.background != null) {
      if (state.background!.type == MediaType.video) {
        rawBackground = _buildBackgroundVideo();
      } else if (state.background!.type == MediaType.image) {
        rawBackground = _buildBackgroundImage(state.background!);
      }
    }

    final backgroundWidget = activeFilter != null
        ? activeFilter.applyWithIntensity(rawBackground, controller.filterIntensity)
        : rawBackground;

    Widget canvasStack = SizedBox.expand(
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // 1. Background Media Layer (with animated filter crossfade)
          AnimatedSwitcher(
            duration: StoryDesignTokens.motionStandard,
            child: KeyedSubtree(
              key: ValueKey('${controller.activeFilterId}_${controller.filterIntensity.toStringAsFixed(2)}'),
              child: backgroundWidget,
            ),
          ),
          // 2. Interactive Layers Stack
          ..._buildLayerStack(context, state, widget.readOnly ? null : controller.editingLayerId),
        ],
      ),
    );

    if (activeEffect != null) {
      canvasStack = activeEffect.apply(context, canvasStack);
    }

    // Live vertical split wipe preview while swiping horizontally (matches Penpot board 06a)
    if (!widget.readOnly && _isWiping && _previewLook != null && _wipeDx != 0) {
      final peek = _previewLook!;
      Widget incomingBg = rawBackground;
      if (peek.isFilter && peek.id != 'normal') {
        final f = FilterPipeline.instance.getFilter(peek.id);
        if (f != null) incomingBg = f.applyWithIntensity(rawBackground, controller.filterIntensity);
      } else if (!peek.isFilter) {
        final e = EffectsEngine.instance.getEffect(peek.id);
        if (e != null) incomingBg = e.apply(context, rawBackground);
      }
      final swipeLeft = _wipeDx < 0;
      final baseCanvas = canvasStack;
      canvasStack = LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final fraction = (_wipeDx.abs() / w).clamp(0.0, 1.0);
          final seamX = swipeLeft ? w * (1 - fraction) : w * fraction;
          return Stack(
            fit: StackFit.expand,
            children: [
              baseCanvas,
              IgnorePointer(
                child: ClipRect(
                  clipper: _VerticalSplitClipper(seamX: seamX, fromRight: swipeLeft),
                  child: KeyedSubtree(
                    key: const ValueKey('wipe_incoming'),
                    child: incomingBg,
                  ),
                ),
              ),
              Positioned(
                top: 0,
                bottom: 0,
                left: (seamX - 1.5).clamp(0.0, w - 3.0),
                width: 3,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.65),
                          blurRadius: 14,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    // Transient frosted effect/filter pill rendered ABOVE the live wipe seam
    if (!widget.readOnly) {
      canvasStack = Stack(
        fit: StackFit.expand,
        children: [
          canvasStack,
          Center(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _effectBadgeLabel != null ? 1.0 : 0.0,
                duration: StoryDesignTokens.motionMicro,
                child: LiquidGlassSurface(
                  tier: GlassTier.regular,
                  borderRadius: StoryDesignTokens.radiusPill,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.sparkles,
                        size: 14,
                        color: StoryDesignTokens.azureGlow,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        _effectBadgeLabel ?? '',
                        style: StoryDesignTokens.uiStyle(
                          12.5,
                          color: StoryDesignTokens.inkPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (widget.readOnly) {
      return canvasStack;
    }

    return SafeZonesOverlay(
      isVisible: controller.isSafeZonesVisible && !controller.isOverlayActive,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerDown,
        onPointerMove: (event) => _handlePointerMove(event, controller),
        onPointerUp: (event) => _handlePointerUp(event, controller),
        onPointerCancel: (event) {
          _activePointers.remove(event.pointer);
          if (_activePointers.isEmpty) _activePointerId = null;
          if (mounted) _cancelWipe();
        },
        child: GestureDetector(
          onTap: () {
            controller.deselect();
            widget.onTapEmpty?.call();
          },
          behavior: HitTestBehavior.opaque,
          child: canvasStack,
        ),
      ),
    );
  }
}

class _VerticalSplitClipper extends CustomClipper<Rect> {
  final double seamX;
  final bool fromRight;

  const _VerticalSplitClipper({required this.seamX, required this.fromRight});

  @override
  Rect getClip(Size size) {
    return fromRight
        ? Rect.fromLTRB(seamX, 0, size.width, size.height)
        : Rect.fromLTRB(0, 0, seamX, size.height);
  }

  @override
  bool shouldReclip(_VerticalSplitClipper oldClipper) =>
      oldClipper.seamX != seamX || oldClipper.fromRight != fromRight;
}
