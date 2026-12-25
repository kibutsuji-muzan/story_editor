import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/editor_layer.dart';
import '../../core/utils/layer_frame_metrics.dart';
import '../../editor/story_editor.dart';
import '../../themes/story_design_tokens.dart';
import '../../../extensions/matrix_extension.dart';

class LayerFrame extends StatefulWidget {
  final EditorLayer layer;
  final Widget child;
  final bool readOnly;

  const LayerFrame({
    super.key,
    required this.layer,
    required this.child,
    this.readOnly = false,
  });

  @override
  State<LayerFrame> createState() => _LayerFrameState();
}

class _LayerFrameState extends State<LayerFrame>
    with TickerProviderStateMixin {
  late ValueNotifier<Matrix4> _matrixNotifier;
  Ticker? _ticker;
  bool _isDragging = false;
  Offset _startFocalPoint = Offset.zero;
  Offset _parentGlobalCenter = Offset.zero;
  double _startTx = 0.0;
  double _startTy = 0.0;
  double _startScale = 1.0;
  double _startRotation = 0.0;

  @override
  void initState() {
    super.initState();
    _matrixNotifier = ValueNotifier(widget.layer.transform.matrix);
  }

  @override
  void didUpdateWidget(covariant LayerFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging &&
        oldWidget.layer.transform.matrix != widget.layer.transform.matrix) {
      _matrixNotifier.value = widget.layer.transform.matrix;
    }
  }

  @override
  void dispose() {
    _matrixNotifier.dispose();
    _ticker?.dispose();
    super.dispose();
  }

  Matrix4 _composeCentered({
    required double tx,
    required double ty,
    required double scale,
    required double rotation,
  }) {
    // T(tx, ty) * R(rotation) * S(scale) inside Transform(alignment: Alignment.center)
    // guarantees scaling and rotation happen strictly around the element's own center.
    return Matrix4.identity()
      ..setTranslationRaw(tx, ty, 0.0)
      ..rotateZ(rotation)
      ..scaleByDouble(scale, scale, 1.0, 1.0);
  }

  void _animateToOffset(Offset target) {
    _stopTicker();
    _ticker = createTicker((elapsed) {
      final current = _matrixNotifier.value.offset;
      final next = Offset.lerp(
        current,
        target,
        LayerFrameMetrics.animationLerpFactor,
      )!;
      final updated = _matrixNotifier.value.clone()
        ..setTranslationRaw(next.dx, next.dy, 0);
      _matrixNotifier.value = updated;
      if ((next - target).distance < LayerFrameMetrics.animationSettleThreshold) {
        final settled = _matrixNotifier.value.clone()
          ..setTranslationRaw(target.dx, target.dy, 0);
        _matrixNotifier.value = settled;
        _stopTicker();
      }
    });
    _ticker?.start();
  }

  void _stopTicker() {
    _ticker?.stop();
    _ticker?.dispose();
    _ticker = null;
  }

  void _onScaleStart(ScaleStartDetails details, StoryEditorController controller) {
    controller.bringLayerToFront(widget.layer.id, select: true);
    _stopTicker();

    final s = _matrixNotifier.value.storage;
    _startTx = s[12];
    _startTy = s[13];
    _startScale = math.sqrt(s[0] * s[0] + s[1] * s[1]);
    if (_startScale <= 0.0001) _startScale = 1.0;
    _startRotation = math.atan2(s[1], s[0]);
    _startFocalPoint = details.focalPoint;
    final parent = context.findRenderObject()?.parent;
    _parentGlobalCenter = (parent is RenderBox && parent.hasSize)
        ? parent.localToGlobal(parent.size.center(Offset.zero))
        : (details.focalPoint - Offset(_startTx, _startTy));
    _isDragging = true;

    controller.trashCan.startDrag();
  }

  void _onScaleUpdate(ScaleUpdateDetails details, StoryEditorController controller) {
    if (!_isDragging) return;
    final delta = details.focalPoint - _startFocalPoint;
    final tx = _startTx + delta.dx;
    final ty = _startTy + delta.dy;
    final scale = math.max(0.001, _startScale * details.scale);
    final rotation = _startRotation + details.rotation;

    final nextMatrix = _composeCentered(
      tx: tx,
      ty: ty,
      scale: scale,
      rotation: rotation,
    );
    final trashCan = controller.trashCan;
    final pointerGlobal = details.focalPoint;
    // With Transform(alignment: Alignment.center), the layer's true global center
    // is always parentCenter + (tx, ty) regardless of scale or rotation.
    final layerCenterGlobal = _parentGlobalCenter + Offset(tx, ty);

    if (trashCan.isSnapped) {
      if (trashCan.checkSnapOut(pointerGlobal)) {
        _stopTicker();
        _matrixNotifier.value = nextMatrix;
        controller.updateLayerTransform(widget.layer.id, nextMatrix);
      }
    } else {
      _stopTicker();
      _matrixNotifier.value = nextMatrix;
      controller.updateLayerTransform(widget.layer.id, nextMatrix);
      if (trashCan.updateDragPositionWithPointer(
        layerCenterGlobal: layerCenterGlobal,
        pointerGlobal: pointerGlobal,
        context: context,
      )) {
        final zone = trashCan.resolveDeleteZone(context);
        _animateToOffset(zone.center - _parentGlobalCenter);
      }
    }
  }

  void _onScaleEnd(ScaleEndDetails details, StoryEditorController controller) {
    if (controller.trashCan.isSnapped) {
      controller.removeLayer(widget.layer.id);
    } else {
      controller.commitTransformHistory();
      controller.deselect();
    }
    _isDragging = false;
    controller.trashCan.endDrag();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.readOnly) {
      return AnimatedBuilder(
        animation: _matrixNotifier,
        builder: (context, child) {
          return Transform(
            alignment: Alignment.center,
            transform: _matrixNotifier.value,
            child: child,
          );
        },
        child: widget.child,
      );
    }

    final controller = StoryEditorScope.of(context, listen: false);

    // Hit-test only the element's own bounds (no surrounding padding or border box).
    final gestureDetector = GestureDetector(
      behavior: HitTestBehavior.deferToChild,
      onTap: () => controller.bringLayerToFront(widget.layer.id, select: true),
      onScaleStart: (details) => _onScaleStart(details, controller),
      onScaleUpdate: (details) => _onScaleUpdate(details, controller),
      onScaleEnd: (details) => _onScaleEnd(details, controller),
      child: ListenableBuilder(
        listenable: controller.trashCan,
        builder: (context, _) {
          final isSelected = controller.selectedLayerId == widget.layer.id &&
              widget.layer.type != LayerType.drawing;
          final isSnapped = controller.trashCan.isSnapped && isSelected;
          // Keep snapped scale at 0.3x for normal layers, and shrink oversized layers into the bin.
          final targetSnappedScale = (LayerFrameMetrics.snappedScale /
                  math.max(1.0, _startScale * 0.65))
              .clamp(0.05, LayerFrameMetrics.snappedScale);
          return AnimatedScale(
            duration: LayerFrameMetrics.scaleAnimationDuration,
            curve: StoryDesignTokens.curveStandard,
            scale: isSnapped ? targetSnappedScale : 1.0,
            child: AnimatedRotation(
              duration: StoryDesignTokens.motionMicro,
              curve: StoryDesignTokens.curveStandard,
              turns: isSnapped ? -0.018 : 0.0,
              child: widget.child,
            ),
          );
        },
      ),
    );

    return AnimatedBuilder(
      animation: _matrixNotifier,
      builder: (context, child) {
        return Transform(
          alignment: Alignment.center,
          transform: _matrixNotifier.value,
          child: child,
        );
      },
      child: gestureDetector,
    );
  }
}
