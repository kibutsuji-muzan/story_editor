import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:story_editor/src/core/utils/trash_can_metrics.dart';
import 'package:story_editor/src/editor/story_editor.dart';
import 'package:story_editor/src/themes/story_design_tokens.dart';

/// Magnetic delete target matching Penpot board `09 · Trash Snap Delete`.
class TrashCan extends StatelessWidget {
  const TrashCan({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = StoryEditorScope.of(context);

    return ListenableBuilder(
      listenable: controller.trashCan,
      builder: (context, _) {
        final trashCan = controller.trashCan;
        final isDragging = trashCan.isDragging;
        final isOver = trashCan.isOverTrash || trashCan.isSnapped;

        return IgnorePointer(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Top release status pill while snapped
              Positioned(
                top: 18,
                left: 0,
                right: 0,
                child: Center(
                  child: AnimatedOpacity(
                    opacity: isDragging && isOver ? 1.0 : 0.0,
                    duration: StoryDesignTokens.motionMicro,
                    child: AnimatedSlide(
                      offset: isDragging && isOver ? Offset.zero : const Offset(0, -0.4),
                      duration: StoryDesignTokens.motionStandard,
                      curve: StoryDesignTokens.curveStandard,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: StoryDesignTokens.dangerSoft.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                          border: Border.all(
                            color: StoryDesignTokens.danger.withValues(alpha: 0.75),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: StoryDesignTokens.danger,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Release to delete layer',
                              style: StoryDesignTokens.uiStyle(
                                12,
                                color: const Color(0xFFFECACA),
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom magnetic target
              if (isDragging)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: _TrashTarget(
                    isOver: isOver,
                    onTargetRect: trashCan.setTargetRect,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TrashTarget extends StatefulWidget {
  final bool isOver;
  final ValueChanged<Rect?> onTargetRect;
  const _TrashTarget({required this.isOver, required this.onTargetRect});

  @override
  State<_TrashTarget> createState() => _TrashTargetState();
}

class _TrashTargetState extends State<_TrashTarget> {
  final GlobalKey _zoneKey = GlobalKey();

  void _reportRect() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _zoneKey.currentContext?.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        final topLeft = box.localToGlobal(Offset.zero);
        widget.onTargetRect(topLeft & box.size);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _reportRect();
  }

  @override
  void didUpdateWidget(covariant _TrashTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOver && !oldWidget.isOver) {
      HapticFeedback.mediumImpact();
    }
    _reportRect();
  }

  @override
  void dispose() {
    widget.onTargetRect(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final margin = TrashCanMetrics.trashMargin(context);
    final isOver = widget.isOver;

    return Padding(
      padding: EdgeInsets.only(bottom: margin + 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            key: _zoneKey,
            width: 120,
            height: 120,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Soft red halo
                AnimatedOpacity(
                  opacity: isOver ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          StoryDesignTokens.danger.withValues(alpha: 0.32),
                          StoryDesignTokens.danger.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
                // Dashed magnetic snap ring
                TweenAnimationBuilder<double>(
                  tween: Tween(end: isOver ? 1.0 : 0.78),
                  duration: const Duration(milliseconds: 220),
                  curve: StoryDesignTokens.curveSpring,
                  builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
                  child: AnimatedOpacity(
                    opacity: isOver ? 0.75 : 0.35,
                    duration: const Duration(milliseconds: 220),
                    child: const CustomPaint(
                      size: Size(100, 100),
                      painter: _DashedRingPainter(),
                    ),
                  ),
                ),
                // Main circular button (fixed 220ms instead of 500µs bug!)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: StoryDesignTokens.curveStandard,
                  width: isOver ? 76 : 62,
                  height: isOver ? 76 : 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isOver
                        ? StoryDesignTokens.danger
                        : StoryDesignTokens.glassStrong,
                    border: Border.all(
                      color: isOver
                          ? const Color(0xFFFCA5A5)
                          : StoryDesignTokens.danger.withValues(alpha: 0.85),
                      width: 2,
                    ),
                    boxShadow: isOver
                        ? [
                            BoxShadow(
                              color: StoryDesignTokens.danger.withValues(alpha: 0.55),
                              blurRadius: 26,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    LucideIcons.trash2,
                    size: isOver ? 28 : 24,
                    color: isOver ? Colors.white : StoryDesignTokens.danger,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedRingPainter extends CustomPainter {
  const _DashedRingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = StoryDesignTokens.danger
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final radius = size.width / 2;
    const segments = 24;
    const sweep = (2 * math.pi) / segments;
    final rect = Rect.fromCircle(center: Offset(radius, radius), radius: radius);
    for (int i = 0; i < segments; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.52, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
