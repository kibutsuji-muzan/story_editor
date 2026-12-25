import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

typedef EffectWidgetBuilder = Widget Function(BuildContext context, Widget child);

/// Representation of a visual/particle/animated effect layer.
class StoryEffect {
  final String id;
  final String name;
  final IconData icon;
  final EffectWidgetBuilder builder;

  const StoryEffect({
    required this.id,
    required this.name,
    required this.icon,
    required this.builder,
  });

  Widget apply(BuildContext context, Widget child) => builder(context, child);
}

/// Central Effects Engine registry for visual overlays.
class EffectsEngine {
  static final EffectsEngine instance = EffectsEngine._internal();

  EffectsEngine._internal() {
    _registerDefaultEffects();
  }

  final Map<String, StoryEffect> _effects = {};

  List<StoryEffect> get allEffects => _effects.values.toList();

  StoryEffect? getEffect(String id) => _effects[id];

  void register(StoryEffect effect) {
    _effects[effect.id] = effect;
  }

  void unregister(String id) {
    _effects.remove(id);
  }

  void _registerDefaultEffects() {
    register(StoryEffect(
      id: 'none',
      name: 'None',
      icon: LucideIcons.ban,
      builder: (context, child) => child,
    ));

    // Vignette Effect: Dark edges focusing attention on the center
    register(StoryEffect(
      id: 'vignette',
      name: 'Vignette',
      icon: LucideIcons.circle,
      builder: (context, child) => Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.85,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.7),
                    ],
                    stops: const [0.5, 0.8, 1.0],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ));

    // Light Leaks: Warm anamorphic sun flares
    register(StoryEffect(
      id: 'light_leaks',
      name: 'Light Leaks',
      icon: LucideIcons.sun,
      builder: (context, child) => Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFFFF5252).withValues(alpha: 0.35),
                      const Color(0xFFFFD700).withValues(alpha: 0.25),
                      Colors.transparent,
                      const Color(0xFFFF4081).withValues(alpha: 0.2),
                    ],
                    stops: const [0.0, 0.3, 0.7, 1.0],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ));

    // Film Grain: Retro camera texture overlay
    register(StoryEffect(
      id: 'grain',
      name: 'Film Grain',
      icon: LucideIcons.aperture,
      builder: (context, child) => Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _FilmGrainPainter(),
              ),
            ),
          ),
        ],
      ),
    ));

    // VHS Scanlines: 90s camcorder aesthetic
    register(StoryEffect(
      id: 'vhs',
      name: 'VHS Retro',
      icon: LucideIcons.video,
      builder: (context, child) => Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ScanlinePainter(),
              ),
            ),
          ),
        ],
      ),
    ));

    // Sparkles / Glitter: Glowing twinkling stars
    register(StoryEffect(
      id: 'sparkles',
      name: 'Sparkles',
      icon: LucideIcons.sparkles,
      builder: (context, child) => Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          const Positioned.fill(
            child: IgnorePointer(
              child: _SparklesOverlay(),
            ),
          ),
        ],
      ),
    ));
  }
}

/// Custom painter for film grain noise.
class _FilmGrainPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1.0;

    final random = math.Random(42);
    for (int i = 0; i < 400; i++) {
      final dx = random.nextDouble() * size.width;
      final dy = random.nextDouble() * size.height;
      canvas.drawCircle(Offset(dx, dy), random.nextDouble() * 1.5, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Custom painter for retro VHS horizontal scanlines.
class _ScanlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.12)
      ..strokeWidth = 1.5;

    for (double y = 0; y < size.height; y += 4.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Animated twinkling sparkles overlay.
class _SparklesOverlay extends StatefulWidget {
  const _SparklesOverlay();

  @override
  State<_SparklesOverlay> createState() => _SparklesOverlayState();
}

class _SparklesOverlayState extends State<_SparklesOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, _) {
        return CustomPaint(
          painter: _SparklesPainter(progress: _animController.value),
        );
      },
    );
  }
}

class _SparklesPainter extends CustomPainter {
  final double progress;
  _SparklesPainter({required this.progress});

  static final List<Offset> _fixedPoints = [
    const Offset(0.2, 0.15),
    const Offset(0.8, 0.25),
    const Offset(0.3, 0.45),
    const Offset(0.7, 0.6),
    const Offset(0.15, 0.75),
    const Offset(0.85, 0.8),
    const Offset(0.5, 0.3),
    const Offset(0.4, 0.85),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final starPaint = Paint()
      ..color = Colors.amberAccent.withValues(alpha: 0.4 + 0.5 * progress)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < _fixedPoints.length; i++) {
      final p = _fixedPoints[i];
      final center = Offset(p.dx * size.width, p.dy * size.height);
      final radius = (4.0 + (i % 3) * 2.0) * (0.8 + 0.4 * progress);

      // Draw 4-point star
      final path = Path()
        ..moveTo(center.dx, center.dy - radius)
        ..quadraticBezierTo(center.dx, center.dy, center.dx + radius, center.dy)
        ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + radius)
        ..quadraticBezierTo(center.dx, center.dy, center.dx - radius, center.dy)
        ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
        ..close();

      canvas.drawPath(path, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SparklesPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
