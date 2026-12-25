import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../addon_api.dart';
import '../../elements/story_element.dart';
import '../../ui/slots/ui_slot_system.dart';
import '../../tools/tool_registry.dart';

/// Example Addon: Confetti Effect Addon
/// Proves that third-party addons can register tools, UI slot buttons, custom elements,
/// particle animations, participate in undo/redo, and be cleanly removed.
class ConfettiAddon implements StoryEditorAddon {
  @override
  String get id => 'addon_confetti';

  @override
  String get name => 'Confetti Particle Addon';

  @override
  String get version => '1.0.0';

  @override
  String get description =>
      'Adds animated celebratory confetti blasts and custom confetti story elements.';

  @override
  String get author => 'Google DeepMind Team';

  @override
  List<AddonPermission> get requestedPermissions => const [
        AddonPermission.editorRead,
        AddonPermission.editorWrite,
        AddonPermission.uiRegister,
      ];

  AddonContext? _context;

  @override
  void initialize(AddonContext context) {
    _context = context;

    // 1. Register custom element renderer
    context.elements.registerElementRenderer('confetti', (ctx, element) {
      return _ConfettiWidget(
        particleCount: element.data['count'] as int? ?? 60,
      );
    });

    // 2. Register tool in ToolRegistry
    ToolRegistry.instance.register(EditorTool(
      id: 'tool_confetti',
      name: 'Confetti',
      icon: LucideIcons.partyPopper,
      priority: 60,
      activate: (ctx, controller) {
        final confettiElement = StoryElement(
          id: 'confetti_${DateTime.now().millisecondsSinceEpoch}',
          type: 'confetti',
          x: 0.5,
          y: 0.5,
          width: 0.8,
          height: 0.8,
          data: {'count': 80},
        );

        controller.addLayer(confettiElement.toEditorLayer());
        context.ui.showToast('🎉 Confetti blast added!');
      },
    ));

    // 3. Register UI Slot widget in editor-toolbar
    UISlotSystem.instance.register('editor-toolbar', (ctx) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.amber.withValues(alpha: 0.25),
          shape: BoxShape.circle,
        ),
        child: IconButton(
          icon: const Icon(LucideIcons.partyPopper, color: Colors.amberAccent, size: 22),
          tooltip: 'Confetti Addon',
          onPressed: () {
            final confettiElement = StoryElement(
              id: 'confetti_${DateTime.now().millisecondsSinceEpoch}',
              type: 'confetti',
              x: 0.5,
              y: 0.5,
              width: 0.8,
              height: 0.8,
              data: {'count': 80},
            );
            _context?.editor.addElement(confettiElement.toEditorLayer());
          },
        ),
      );
    });
  }

  @override
  void destroy() {
    _context?.elements.unregisterElementRenderer('confetti');
    ToolRegistry.instance.unregister('tool_confetti');
    UISlotSystem.instance.unregisterAll('editor-toolbar');
    _context = null;
  }
}

class _ConfettiWidget extends StatefulWidget {
  final int particleCount;

  const _ConfettiWidget({this.particleCount = 60});

  @override
  State<_ConfettiWidget> createState() => _ConfettiWidgetState();
}

class _ConfettiWidgetState extends State<_ConfettiWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late List<_ConfettiParticle> _particles;

  @override
  void initState() {
    super.initState();
    final random = math.Random();
    _particles = List.generate(widget.particleCount, (i) {
      return _ConfettiParticle(
        x: random.nextDouble(),
        y: random.nextDouble() * 0.3,
        size: 6.0 + random.nextDouble() * 8.0,
        speedX: (random.nextDouble() - 0.5) * 0.6,
        speedY: 0.4 + random.nextDouble() * 0.8,
        color: [
          Colors.redAccent,
          Colors.blueAccent,
          Colors.amberAccent,
          Colors.greenAccent,
          Colors.purpleAccent,
          Colors.pinkAccent,
        ][random.nextInt(6)],
        rotation: random.nextDouble() * math.pi * 2,
        rotationSpeed: (random.nextDouble() - 0.5) * 6,
      );
    });

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          size: const Size(300, 300),
          painter: _ConfettiPainter(
            particles: _particles,
            progress: _controller.value,
          ),
        );
      },
    );
  }
}

class _ConfettiParticle {
  final double x;
  final double y;
  final double size;
  final double speedX;
  final double speedY;
  final Color color;
  final double rotation;
  final double rotationSpeed;

  _ConfettiParticle({
    required this.x,
    required this.y,
    required this.size,
    required this.speedX,
    required this.speedY,
    required this.color,
    required this.rotation,
    required this.rotationSpeed,
  });
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiParticle> particles;
  final double progress;

  _ConfettiPainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final currentY = ((p.y + p.speedY * progress) % 1.0) * size.height;
      final currentX = ((p.x + p.speedX * progress) % 1.0) * size.width;
      final currentRot = p.rotation + p.rotationSpeed * progress;

      final paint = Paint()
        ..color = p.color.withValues(alpha: 0.9)
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(currentX, currentY);
      canvas.rotate(currentRot);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
