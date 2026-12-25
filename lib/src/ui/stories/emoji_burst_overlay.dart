import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Controller that triggers bottom-to-half-screen fading emoji bursts inside
/// [StoryPreviewScreen] and [StoryViewerScreen].
class EmojiBurstController extends ChangeNotifier {
  final List<_EmojiBurstSpec> _bursts = [];
  int _seq = 0;

  List<_EmojiBurstSpec> get _active => List.unmodifiable(_bursts);

  void spawn(String emoji, {int count = 11}) {
    if (emoji.isEmpty) return;
    _bursts.add(_EmojiBurstSpec(id: _seq++, emoji: emoji, count: count));
    notifyListeners();
  }

  void _remove(int id) {
    _bursts.removeWhere((b) => b.id == id);
  }
}

class _EmojiBurstSpec {
  final int id;
  final String emoji;
  final int count;

  const _EmojiBurstSpec({
    required this.id,
    required this.emoji,
    required this.count,
  });
}

/// Non-interactive overlay rendering rising, drifting, fading emoji particles
/// from the bottom edge to roughly half the screen height.
class EmojiBurstOverlay extends StatelessWidget {
  final EmojiBurstController controller;

  const EmojiBurstOverlay({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: controller,
        builder: (_, _) => Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            for (final spec in controller._active)
              _EmojiBurstGroup(
                key: ValueKey('burst_${spec.id}'),
                spec: spec,
                onComplete: () => controller._remove(spec.id),
              ),
          ],
        ),
      ),
    );
  }
}

class _ParticleConfig {
  final double startXFraction;
  final double driftX;
  final double swayAmp;
  final double swayFreq;
  final double peakFraction; // fraction of screen height travelled upward
  final double delay; // 0..0.32
  final double end; // 0.72..1.0
  final double size;

  const _ParticleConfig({
    required this.startXFraction,
    required this.driftX,
    required this.swayAmp,
    required this.swayFreq,
    required this.peakFraction,
    required this.delay,
    required this.end,
    required this.size,
  });
}

class _EmojiBurstGroup extends StatefulWidget {
  final _EmojiBurstSpec spec;
  final VoidCallback onComplete;

  const _EmojiBurstGroup({
    super.key,
    required this.spec,
    required this.onComplete,
  });

  @override
  State<_EmojiBurstGroup> createState() => _EmojiBurstGroupState();
}

class _EmojiBurstGroupState extends State<_EmojiBurstGroup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final List<_ParticleConfig> _particles;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(widget.spec.id * 997 + widget.spec.emoji.hashCode);
    _particles = List.generate(widget.spec.count, (i) {
      final spread = (i + 0.5) / widget.spec.count;
      return _ParticleConfig(
        startXFraction: (0.12 + spread * 0.76 + (rng.nextDouble() - 0.5) * 0.08)
            .clamp(0.08, 0.92),
        driftX: (rng.nextDouble() - 0.5) * 56,
        swayAmp: 10 + rng.nextDouble() * 14,
        swayFreq: 1.5 + rng.nextDouble() * 1.4,
        peakFraction: 0.44 + rng.nextDouble() * 0.14,
        delay: rng.nextDouble() * 0.22,
        end: 0.78 + rng.nextDouble() * 0.22,
        size: 24 + rng.nextDouble() * 16,
      );
    });
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        return AnimatedBuilder(
          animation: _anim,
          builder: (_, _) => Stack(
            clipBehavior: Clip.none,
            children: [
              for (final p in _particles) _buildParticle(p, w, h),
            ],
          ),
        );
      },
    );
  }

  Widget _buildParticle(_ParticleConfig p, double w, double h) {
    final span = (p.end - p.delay).clamp(0.2, 1.0);
    final rawT = ((_anim.value - p.delay) / span).clamp(0.0, 1.0);
    if (rawT <= 0.0 || rawT >= 1.0) return const SizedBox.shrink();

    final eased = Curves.easeOutCubic.transform(rawT);
    final x = p.startXFraction * w +
        p.driftX * eased +
        math.sin(rawT * math.pi * p.swayFreq) * p.swayAmp;
    final y = h - (h * p.peakFraction * eased) + 8;

    // Fade in fast, stay bright mid-flight, fade cleanly near half screen.
    final opacity = rawT < 0.15
        ? rawT / 0.15
        : rawT > 0.62
            ? ((1.0 - rawT) / 0.38).clamp(0.0, 1.0)
            : 1.0;
    final scale = rawT < 0.18
        ? 0.65 + (rawT / 0.18) * 0.45
        : 1.10 - (rawT - 0.18) * 0.18;

    return Positioned(
      left: x - p.size / 2,
      top: y - p.size / 2,
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: scale,
          child: Text(
            widget.spec.emoji,
            style: TextStyle(fontSize: p.size, height: 1.0),
          ),
        ),
      ),
    );
  }
}
