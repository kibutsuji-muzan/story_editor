import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import 'drawing_engine.dart';

/// Fullscreen Liquid Glass drawing overlay matching Penpot board `05 · Drawing Overlay`:
/// - Zero bottom sheet
/// - Left vertical glass color rail
/// - Right vertical glass stroke-width slider + mono readout
/// - Bottom horizontal closable stroke-type bar
class DrawingCanvasOverlay extends StatefulWidget {
  final List<DrawingPath> initialPaths;
  final void Function(List<DrawingPath> paths) onDone;
  final VoidCallback onCancel;

  const DrawingCanvasOverlay({
    super.key,
    this.initialPaths = const [],
    required this.onDone,
    required this.onCancel,
  });

  @override
  State<DrawingCanvasOverlay> createState() => _DrawingCanvasOverlayState();
}

class _DrawingCanvasOverlayState extends State<DrawingCanvasOverlay> {
  final List<DrawingPath> _paths = [];
  final List<DrawingPath> _redoStack = [];
  List<DrawingPoint>? _currentPoints;

  DrawingBrushType _selectedBrush = DrawingBrushType.pen;
  Color _selectedColor = StoryDesignTokens.inkPrimary;
  double _strokeWidth = 6.0;
  bool _showStrokeBar = true;

  static const List<Color> _palette = [
    StoryDesignTokens.inkPrimary,
    StoryDesignTokens.obsidian,
    StoryDesignTokens.azure,
    StoryDesignTokens.danger,
    StoryDesignTokens.amber,
    StoryDesignTokens.friends,
    Color(0xFFBF5AF2),
  ];

  @override
  void initState() {
    super.initState();
    _paths.addAll(widget.initialPaths);
  }

  void _onPanStart(DragStartDetails details) {
    setState(() {
      _currentPoints = [DrawingPoint(details.localPosition.dx, details.localPosition.dy)];
      _redoStack.clear();
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _currentPoints?.add(DrawingPoint(details.localPosition.dx, details.localPosition.dy));
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_currentPoints != null && _currentPoints!.isNotEmpty) {
      setState(() {
        _paths.add(DrawingPath(
          points: List.from(_currentPoints!),
          colorValue: _selectedColor.toARGB32(),
          strokeWidth: _strokeWidth,
          brushType: _selectedBrush,
        ));
        _currentPoints = null;
      });
    }
  }

  void _undo() {
    if (_paths.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _redoStack.add(_paths.removeLast()));
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _paths.add(_redoStack.removeLast()));
  }

  void _clear() {
    if (_paths.isEmpty) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _redoStack.addAll(_paths);
      _paths.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final activePath = _currentPoints != null && _currentPoints!.length > 1
        ? DrawingPath(
            points: _currentPoints!,
            colorValue: _selectedColor.toARGB32(),
            strokeWidth: _strokeWidth,
            brushType: _selectedBrush,
          )
        : null;

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.06),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Live drawing canvas
          GestureDetector(
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            child: CustomPaint(
              size: Size.infinite,
              painter: DrawingPainter(paths: _paths, activePath: activePath),
            ),
          ),

          // 2. Top bar: Cancel · Undo/Redo/Clear (conditional) · glossy Azure Done
          Positioned(
            top: padding.top + 12,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GlassCircleButton(
                  icon: LucideIcons.x,
                  tooltip: 'Cancel',
                  onPressed: widget.onCancel,
                ),
                if (_paths.isNotEmpty || _redoStack.isNotEmpty)
                  LiquidGlassSurface(
                    tier: GlassTier.regular,
                    borderRadius: StoryDesignTokens.radiusPill,
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _BarAction(
                          icon: LucideIcons.undo2,
                          enabled: _paths.isNotEmpty,
                          onTap: _undo,
                        ),
                        _BarAction(
                          icon: LucideIcons.redo2,
                          enabled: _redoStack.isNotEmpty,
                          onTap: _redo,
                        ),
                        _BarAction(
                          icon: LucideIcons.trash2,
                          enabled: _paths.isNotEmpty,
                          color: StoryDesignTokens.danger,
                          onTap: _clear,
                        ),
                      ],
                    ),
                  ),
                GlassCircleButton(
                  icon: LucideIcons.check,
                  tooltip: 'Done',
                  tier: GlassTier.azure,
                  size: 44,
                  iconSize: 21,
                  onPressed: () => widget.onDone(_paths),
                ),
              ],
            ),
          ),

          // 3. Left vertical frosted glass color rail
          Positioned(
            left: 14,
            top: padding.top + 96,
            bottom: padding.bottom + 96,
            child: Center(
              child: LiquidGlassSurface(
                tier: GlassTier.regular,
                borderRadius: StoryDesignTokens.radiusPill,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 7),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < _palette.length; i++) ...[
                        if (i > 0) const SizedBox(height: 11),
                        _ColorDot(
                          color: _palette[i],
                          selected: _palette[i] == _selectedColor,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedColor = _palette[i]);
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 4. Right vertical frosted glass stroke-width slider
          Positioned(
            right: 12,
            top: padding.top + 112,
            bottom: padding.bottom + 112,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiquidGlassSurface(
                    tier: GlassTier.regular,
                    borderRadius: StoryDesignTokens.radiusPill,
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    child: Text(
                      '${_strokeWidth.round()}px',
                      style: StoryDesignTokens.monoStyle(
                        10.5,
                        color: StoryDesignTokens.inkPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: LiquidGlassSurface(
                      tier: GlassTier.regular,
                      borderRadius: StoryDesignTokens.radiusPill,
                      width: 40,
                      height: 210,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            activeTrackColor: StoryDesignTokens.azure,
                            inactiveTrackColor: Colors.white.withValues(alpha: 0.24),
                            thumbColor: Colors.white,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                            overlayColor: StoryDesignTokens.azure.withValues(alpha: 0.20),
                          ),
                          child: Slider(
                            value: _strokeWidth,
                            min: 2.0,
                            max: 24.0,
                            onChanged: (v) => setState(() => _strokeWidth = v),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 5. Horizontal closable stroke-type bar at bottom
          Positioned(
            left: 16,
            right: 16,
            bottom: padding.bottom + 20,
            child: Center(
              child: AnimatedSwitcher(
                duration: StoryDesignTokens.motionStandard,
                switchInCurve: StoryDesignTokens.curveStandard,
                switchOutCurve: StoryDesignTokens.curveStandard,
                child: _showStrokeBar
                    ? LiquidGlassSurface(
                        key: const ValueKey('stroke_bar_open'),
                        tier: GlassTier.regular,
                        borderRadius: StoryDesignTokens.radiusPill,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _brushPill(DrawingBrushType.pen, 'Pen', LucideIcons.penTool),
                              const SizedBox(width: 6),
                              _brushPill(DrawingBrushType.marker, 'Marker', LucideIcons.highlighter),
                              const SizedBox(width: 6),
                              _brushPill(DrawingBrushType.neon, 'Neon', LucideIcons.sparkles),
                              const SizedBox(width: 6),
                              _brushPill(DrawingBrushType.eraser, 'Erase', LucideIcons.eraser),
                              Container(
                                width: 1,
                                height: 22,
                                margin: const EdgeInsets.symmetric(horizontal: 8),
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                              GlassCircleButton(
                                icon: LucideIcons.x,
                                tooltip: 'Close brush bar',
                                tier: GlassTier.thin,
                                size: 32,
                                iconSize: 15,
                                onPressed: () => setState(() => _showStrokeBar = false),
                              ),
                            ],
                          ),
                        ),
                      )
                    : GlassPillButton(
                        key: const ValueKey('stroke_bar_closed'),
                        label: 'Brushes',
                        icon: LucideIcons.brush,
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        onPressed: () => setState(() => _showStrokeBar = true),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _brushPill(DrawingBrushType brush, String label, IconData icon) {
    final selected = _selectedBrush == brush;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedBrush = brush);
      },
      child: AnimatedContainer(
        duration: StoryDesignTokens.motionMicro,
        curve: StoryDesignTokens.curveStandard,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? StoryDesignTokens.glassColor(GlassTier.light) : null,
          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? StoryDesignTokens.inkInverse : StoryDesignTokens.inkPrimary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: StoryDesignTokens.uiStyle(
                11.5,
                color: selected ? StoryDesignTokens.inkInverse : StoryDesignTokens.inkSecondary,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: StoryDesignTokens.motionMicro,
        curve: StoryDesignTokens.curveSpring,
        width: selected ? 26 : 22,
        height: selected ? 26 : 22,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? StoryDesignTokens.azure
                : Colors.white.withValues(alpha: 0.30),
            width: selected ? 2.5 : 1,
          ),
        ),
      ),
    );
  }
}

class _BarAction extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final Color? color;
  final VoidCallback onTap;

  const _BarAction({
    required this.icon,
    required this.enabled,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: enabled ? onTap : null,
      iconSize: 18,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      padding: EdgeInsets.zero,
      icon: Icon(
        icon,
        color: enabled
            ? (color ?? StoryDesignTokens.inkPrimary)
            : StoryDesignTokens.inkMuted,
      ),
    );
  }
}
