import 'package:flutter/material.dart';
import '../themes/story_design_tokens.dart';

/// Animated Instagram/Snapchat safe-zone guides matching Penpot board `03`.
class SafeZonesOverlay extends StatelessWidget {
  final bool isVisible;
  final Widget child;

  const SafeZonesOverlay({
    super.key,
    required this.isVisible,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: isVisible ? 1.0 : 0.0,
              duration: StoryDesignTokens.motionStandard,
              curve: StoryDesignTokens.curveStandard,
              child: const Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: _SafeZonesPainter()),
                  // Positioned at top: 116 to stay clear of the floating HUD buttons.
                  Positioned(
                    top: 116,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: _GuideTag(label: 'TOP SAFE · 85 PX'),
                    ),
                  ),
                  Positioned(
                    bottom: 120,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: _GuideTag(label: 'BOTTOM SAFE · 110 PX'),
                    ),
                  ),
                  Positioned(
                    left: 22,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _SideValue(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GuideTag extends StatelessWidget {
  final String label;
  const _GuideTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: StoryDesignTokens.guideSoft.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
        border: Border.all(
          color: StoryDesignTokens.guide.withValues(alpha: 0.55),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: StoryDesignTokens.monoStyle(
          9.5,
          color: StoryDesignTokens.guide,
          weight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _SideValue extends StatelessWidget {
  const _SideValue();

  @override
  Widget build(BuildContext context) {
    return Text(
      '16',
      style: StoryDesignTokens.monoStyle(
        10,
        color: StoryDesignTokens.guide,
        weight: FontWeight.w600,
      ),
    );
  }
}

class _SafeZonesPainter extends CustomPainter {
  const _SafeZonesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final guidePaint = Paint()
      ..color = StoryDesignTokens.guide.withValues(alpha: 0.85)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final sidePaint = Paint()
      ..color = StoryDesignTokens.guide.withValues(alpha: 0.55)
      ..strokeWidth = 1.2;

    final fillPaint = Paint()
      ..color = StoryDesignTokens.guide.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;

    const topSafe = 85.0;
    const bottomSafe = 110.0;
    const sideMargin = 16.0;

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, topSafe), fillPaint);
    canvas.drawLine(const Offset(0, topSafe), Offset(size.width, topSafe), guidePaint);

    canvas.drawRect(
      Rect.fromLTWH(0, size.height - bottomSafe, size.width, bottomSafe),
      fillPaint,
    );
    canvas.drawLine(
      Offset(0, size.height - bottomSafe),
      Offset(size.width, size.height - bottomSafe),
      guidePaint,
    );

    canvas.drawLine(
      const Offset(sideMargin, topSafe),
      Offset(sideMargin, size.height - bottomSafe),
      sidePaint,
    );
    canvas.drawLine(
      Offset(size.width - sideMargin, topSafe),
      Offset(size.width - sideMargin, size.height - bottomSafe),
      sidePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
