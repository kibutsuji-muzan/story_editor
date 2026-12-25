import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/editor_defaults.dart';
import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/config.dart';
import '../../core/utils/layer_utils.dart';
import '../../plugins/plugin_registry.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import 'text_layer.dart';

/// Dark-room text editor sheet matching Penpot board `04 · Text Editor Sheet`.
class _QuickTagPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickTagPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: LiquidGlassSurface(
        tier: GlassTier.thin,
        borderRadius: StoryDesignTokens.radiusPill,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: StoryDesignTokens.inkPrimary),
            const SizedBox(width: 6),
            Text(label, style: StoryDesignTokens.uiStyle(12.5, weight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class TextEditorSheet extends StatefulWidget {
  final StoryEditorController controller;
  final TextLayer? existingLayer;
  final PluginRegistry? pluginRegistry;

  const TextEditorSheet({
    super.key,
    required this.controller,
    this.existingLayer,
    this.pluginRegistry,
  });

  @override
  State<TextEditorSheet> createState() => _TextEditorSheetState();
}

class _TextEditorSheetState extends State<TextEditorSheet> {
  final TextEditingController _txtController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  int _findex = 0;
  int _cindex = 0;
  double _fontSize = 44.0;
  TextAlign _textAlign = TextAlign.center;
  bool _hasBackground = false;
  bool _showColors = false;
  double _letterSpacing = 0.0;
  bool _disposed = false;
  bool _finalized = false;

  late final String _layerId;
  late final bool _isNewLayer;

  @override
  void initState() {
    super.initState();
    _isNewLayer = widget.existingLayer == null;
    _layerId = widget.existingLayer?.id ?? LayerUtils.generateUniqueId('text');

    final colors = TextEditorsChoices.colors;
    final fonts = TextEditorsChoices.fonts;

    if (!_isNewLayer) {
      final existing = widget.existingLayer!;
      final colorIdx = StoryEditorConfig.findColorIndex(existing.color.toARGB32());
      if (colorIdx != -1) _cindex = colorIdx;
      final fontIdx = fonts.indexWhere((f) => f.name == existing.fontFamily);
      if (fontIdx != -1) _findex = fontIdx;
      _fontSize = existing.fontSize.clamp(16.0, 72.0);
      _textAlign = existing.textAlign;
      _hasBackground = existing.hasBackground;
      _txtController.text = existing.text;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_disposed) {
          widget.controller.addLayerWithoutHistory(
            TextLayer(
              id: _layerId,
              text: '',
              color: colors.isNotEmpty ? colors[_cindex].color : StoryDesignTokens.inkPrimary,
              fontFamily: fonts.isNotEmpty ? fonts[_findex].name : 'Inter',
              fontSize: _fontSize,
              textAlign: _textAlign,
              hasBackground: _hasBackground,
            ),
          );
          widget.controller.setOverlayActive(true, editingLayerId: _layerId);
        }
      });
    }

    if (!_isNewLayer) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_disposed) {
          widget.controller.setOverlayActive(true, editingLayerId: _layerId);
        }
      });
    }

    _txtController.addListener(_updateLayer);
  }

  void _updateLayer() {
    final colors = TextEditorsChoices.colors;
    final fonts = TextEditorsChoices.fonts;
    final color = colors.isNotEmpty ? colors[_cindex].color : StoryDesignTokens.inkPrimary;
    final fontName = fonts.isNotEmpty ? fonts[_findex].name : 'Inter';

    final existing = widget.controller.layerById(_layerId);
    if (existing is TextLayer) {
      widget.controller.updateLayerWithoutHistory(
        existing.copyWith(
          text: _txtController.text,
          color: color,
          fontFamily: fontName,
          fontSize: _fontSize,
          textAlign: _textAlign,
          hasBackground: _hasBackground,
        ),
      );
    } else if (_isNewLayer) {
      widget.controller.addLayerWithoutHistory(
        TextLayer(
          id: _layerId,
          text: _txtController.text,
          color: color,
          fontFamily: fontName,
          fontSize: _fontSize,
          textAlign: _textAlign,
          hasBackground: _hasBackground,
        ),
      );
    }
  }

  void _cycleAlign() {
    HapticFeedback.selectionClick();
    setState(() {
      _textAlign = switch (_textAlign) {
        TextAlign.left => TextAlign.center,
        TextAlign.center => TextAlign.right,
        _ => TextAlign.left,
      };
    });
    _updateLayer();
  }

  void _toggleBackground() {
    HapticFeedback.selectionClick();
    setState(() => _hasBackground = !_hasBackground);
    _updateLayer();
  }

  void _finalize(String trimmed) {
    if (_finalized) return;
    _finalized = true;
    widget.controller.setOverlayActive(false);
    if (trimmed.isEmpty) {
      widget.controller.removeLayer(_layerId);
    } else {
      widget.controller.commitTransformHistory();
    }
  }

  void _close() {
    _focusNode.unfocus();
    _finalize(_txtController.text.trim());
    Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    _disposed = true;
    _txtController.removeListener(_updateLayer);
    final trimmed = _txtController.text.trim();
    _txtController.dispose();
    _focusNode.dispose();

    // Defer notification if dismissed via back/barrier so we never call notifyListeners during unmount.
    if (!_finalized) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finalize(trimmed));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fonts = TextEditorsChoices.fonts;
    final colors = TextEditorsChoices.colors;
    final fontName = fonts.isNotEmpty ? fonts[_findex].name : 'Inter';
    final activeColor = colors.isNotEmpty ? colors[_cindex].color : StoryDesignTokens.inkPrimary;

    final storyFont = StoryEditorConfig.findFont(fontName) ??
        StoryFont(
          name: fontName,
          styleBuilder: (style) => style.copyWith(fontFamily: fontName),
        );
    final textFieldStyle = storyFont.styleBuilder(
      TextStyle(
        fontSize: _fontSize,
        color: activeColor,
        fontWeight: FontWeight.w600,
        letterSpacing: _letterSpacing,
        decoration: TextDecoration.none,
      ),
    );

    final alignIcon = switch (_textAlign) {
      TextAlign.left => LucideIcons.alignLeft,
      TextAlign.right => LucideIcons.alignRight,
      _ => LucideIcons.alignCenter,
    };

    return Scaffold(
      backgroundColor: StoryDesignTokens.scrim,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar: Cancel frosted pill left · glossy Azure check circle right (Penpot 04)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  GlassPillButton(
                    label: 'Cancel',
                    tier: GlassTier.thin,
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onPressed: () {
                      _focusNode.unfocus();
                      if (_isNewLayer) {
                        _txtController.clear();
                      }
                      _finalize(_isNewLayer ? '' : _txtController.text.trim());
                      Navigator.of(context).maybePop();
                    },
                  ),
                  const Spacer(),
                  GlassCircleButton(
                    icon: LucideIcons.check,
                    tooltip: 'Done',
                    tier: GlassTier.azure,
                    size: 44,
                    iconSize: 21,
                    onPressed: _close,
                  ),
                ],
              ),
            ),

            // Center editable text (single Hero instance visible; behind layer hidden)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Hero(
                    tag: _layerId,
                    child: Material(
                      color: Colors.transparent,
                      child: AnimatedContainer(
                        duration: StoryDesignTokens.motionMicro,
                        padding: EdgeInsets.symmetric(
                          horizontal: _hasBackground ? 16 : 8,
                          vertical: _hasBackground ? 10 : 4,
                        ),
                        decoration: _hasBackground
                            ? BoxDecoration(
                                color: StoryDesignTokens.obsidian.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(20),
                                border: StoryDesignTokens.hairlineBorder(0.10),
                              )
                            : null,
                        child: TextField(
                          focusNode: _focusNode,
                          autofocus: true,
                          maxLines: null,
                          cursorColor: StoryDesignTokens.azure,
                          style: textFieldStyle,
                          textAlign: _textAlign,
                          controller: _txtController,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Type something…',
                            hintStyle: TextStyle(color: Colors.white38),
                            isCollapsed: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Horizontal font-size slider inside frosted Liquid Glass capsule directly above fonts
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LiquidGlassSurface(
                tier: GlassTier.regular,
                borderRadius: StoryDesignTokens.radiusPill,
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Text(
                      'SIZE',
                      style: StoryDesignTokens.monoStyle(
                        10,
                        color: StoryDesignTokens.inkSecondary,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 4,
                          activeTrackColor: StoryDesignTokens.azure,
                          inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
                          thumbColor: Colors.white,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                          overlayColor: StoryDesignTokens.azure.withValues(alpha: 0.20),
                        ),
                        child: Slider(
                          value: _fontSize,
                          min: 16,
                          max: 72,
                          onChanged: (v) {
                            setState(() => _fontSize = v);
                            _updateLayer();
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_fontSize.round()} px',
                      style: StoryDesignTokens.monoStyle(
                        11,
                        color: StoryDesignTokens.azureGlow,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Font style pill carousel (matches Penpot board 04)
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: fonts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final font = fonts[idx];
                  final selected = idx == _findex;
                  final fObj = StoryEditorConfig.findFont(font.name) ??
                      StoryFont(
                        name: font.name,
                        styleBuilder: (s) => s.copyWith(fontFamily: font.name),
                      );
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _findex = idx);
                      _updateLayer();
                    },
                    child: LiquidGlassSurface(
                      tier: selected ? GlassTier.light : GlassTier.thin,
                      borderRadius: StoryDesignTokens.radiusPill,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      height: 38,
                      child: Center(
                        child: Text(
                          font.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: fObj.styleBuilder(
                            TextStyle(
                              fontSize: 13.5,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected
                                  ? StoryDesignTokens.inkInverse
                                  : StoryDesignTokens.inkPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // Frosted Formatting Icon Bar (matches Penpot board 04)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LiquidGlassSurface(
                tier: GlassTier.regular,
                borderRadius: StoryDesignTokens.radiusPill,
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _showColors = !_showColors),
                      child: Container(
                        width: 42,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _showColors
                              ? Colors.white.withValues(alpha: 0.22)
                              : Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(17),
                        ),
                        child: Text(
                          'Aa',
                          style: StoryDesignTokens.uiStyle(14, weight: FontWeight.w700),
                        ),
                      ),
                    ),
                    // Color wheel button
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _showColors = !_showColors);
                      },
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const SweepGradient(
                            colors: [
                              Color(0xFFFF375F),
                              Color(0xFFFFD60A),
                              Color(0xFF30D158),
                              Color(0xFF0A84FF),
                              Color(0xFFFF375F),
                            ],
                          ),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Text alignment',
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                      icon: Icon(alignIcon, size: 19, color: StoryDesignTokens.inkPrimary),
                      onPressed: _cycleAlign,
                    ),
                    GestureDetector(
                      onTap: _toggleBackground,
                      child: Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _hasBackground ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.5),
                        ),
                        child: Text(
                          'A',
                          style: StoryDesignTokens.uiStyle(
                            14,
                            weight: FontWeight.w700,
                            color: _hasBackground
                                ? StoryDesignTokens.inkInverse
                                : StoryDesignTokens.inkPrimary,
                          ),
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _letterSpacing = _letterSpacing == 0.0
                              ? 1.5
                              : (_letterSpacing == 1.5 ? 3.0 : 0.0);
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        child: Text(
                          'A+',
                          style: StoryDesignTokens.uiStyle(
                            14,
                            weight: FontWeight.w700,
                            color: _letterSpacing > 0
                                ? StoryDesignTokens.azureGlow
                                : StoryDesignTokens.inkPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Conditional Color Swatch Strip (slides in cleanly)
            AnimatedSize(
              duration: StoryDesignTokens.motionStandard,
              curve: StoryDesignTokens.curveSheet,
              child: _showColors
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: colors.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, idx) {
                            final item = colors[idx];
                            final selected = idx == _cindex;
                            return Center(
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _cindex = idx);
                                  _updateLayer();
                                },
                                child: AnimatedContainer(
                                  duration: StoryDesignTokens.motionMicro,
                                  curve: StoryDesignTokens.curveSpring,
                                  width: selected ? 32 : 24,
                                  height: selected ? 32 : 24,
                                  decoration: BoxDecoration(
                                    color: item.color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selected
                                          ? StoryDesignTokens.azure
                                          : Colors.white.withValues(alpha: 0.35),
                                      width: selected ? 2.5 : 1,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 10),

            // Quick tag pills above keyboard (Penpot 04)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _QuickTagPill(
                  icon: LucideIcons.atSign,
                  label: 'Mention',
                  onTap: () {
                    final t = _txtController.text;
                    _txtController.text = '$t@';
                    _txtController.selection = TextSelection.collapsed(
                      offset: _txtController.text.length,
                    );
                  },
                ),
                const SizedBox(width: 10),
                _QuickTagPill(
                  icon: LucideIcons.mapPin,
                  label: 'Location',
                  onTap: () {
                    _close();
                    (widget.pluginRegistry ?? PluginRegistry.instance)
                        .handleTap('location', context, widget.controller);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
