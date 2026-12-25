import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/editor_layer.dart';
import '../../core/utils/layer_utils.dart';
import '../../plugins/editor_plugin.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import '../../widgets/story_sticker_surface.dart';
import 'emoji_slider_layer.dart';

class EmojiSliderPlugin extends EditorPlugin {
  /// Optional host callback invoked when a viewer drags the slider during playback.
  static void Function(EmojiSliderLayer layer, double value)? onValueChanged;

  const EmojiSliderPlugin()
      : super(id: 'emoji_slider', name: 'Slider', icon: LucideIcons.slidersHorizontal);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.emojiSlider};

  @override
  Set<String> get supportedWidgetTypes => const {'emoji_slider', 'slider'};

  @override
  EditorLayer createLayer() => EmojiSliderLayer(id: '');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    return _EmojiSliderCard(layer: layer as EmojiSliderLayer);
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => (layer as EmojiSliderLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) => EmojiSliderLayer.fromJson(json);

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await showStoryWidgetSheet(
      context,
      controller,
      (_) => _EmojiSliderPickerSheet(controller: controller),
    );
  }
}

class _EmojiSliderCard extends StatefulWidget {
  final EmojiSliderLayer layer;
  const _EmojiSliderCard({required this.layer});

  @override
  State<_EmojiSliderCard> createState() => _EmojiSliderCardState();
}

class _EmojiSliderCardState extends State<_EmojiSliderCard> {
  late double _value = widget.layer.value;
  bool _dragging = false;

  @override
  void didUpdateWidget(covariant _EmojiSliderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layer.value != widget.layer.value && !_dragging) {
      _value = widget.layer.value;
    }
  }

  void _updateFromDx(double dx, double trackWidth) {
    if (trackWidth <= 0) return;
    final next = (dx / trackWidth).clamp(0.0, 1.0);
    if ((next == 0.0 && _value != 0.0) || (next == 1.0 && _value != 1.0)) {
      HapticFeedback.selectionClick();
    }
    setState(() => _value = next);
    EmojiSliderPlugin.onValueChanged?.call(widget.layer, next);
  }

  @override
  Widget build(BuildContext context) {
    final palette = StoryWidgetPalette.of(widget.layer.style);

    return StoryStickerCard(
      theme: widget.layer.style,
      width: 248,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.layer.prompt.isNotEmpty) ...[
            Text(
              widget.layer.prompt,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: StoryDesignTokens.uiStyle(
                15,
                color: palette.foreground,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              const thumbSize = 28.0;
              final usableWidth = constraints.maxWidth - thumbSize;
              final left = usableWidth * _value;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) {
                  setState(() => _dragging = true);
                  _updateFromDx(d.localPosition.dx - thumbSize / 2, usableWidth);
                },
                onHorizontalDragUpdate: (d) {
                  _updateFromDx(d.localPosition.dx - thumbSize / 2, usableWidth);
                },
                onHorizontalDragEnd: (_) => setState(() => _dragging = false),
                onHorizontalDragCancel: () => setState(() => _dragging = false),
                child: SizedBox(
                  height: 36,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    clipBehavior: Clip.none,
                    children: [
                      // Track background
                      Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                        ),
                      ),
                      // Filled track
                      Container(
                        width: (left + thumbSize / 2).clamp(8.0, constraints.maxWidth),
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                        ),
                      ),
                      // Emoji thumb
                      Positioned(
                        left: left,
                        child: AnimatedScale(
                          scale: _dragging ? 1.24 : 1.0,
                          duration: StoryDesignTokens.motionMicro,
                          curve: StoryDesignTokens.curveSpring,
                          child: SizedBox(
                            width: thumbSize,
                            height: thumbSize,
                            child: Center(
                              child: Text(
                                widget.layer.emoji,
                                style: const TextStyle(fontSize: 22, height: 1.0),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EmojiSliderPickerSheet extends StatefulWidget {
  final StoryEditorController controller;
  const _EmojiSliderPickerSheet({required this.controller});

  @override
  State<_EmojiSliderPickerSheet> createState() => _EmojiSliderPickerSheetState();
}

class _EmojiSliderPickerSheetState extends State<_EmojiSliderPickerSheet> {
  final _promptCtrl = TextEditingController();
  String _emoji = '🔥';
  StoryWidgetTheme _style = StoryWidgetTheme.light;

  static const _emojis = ['🔥', '😍', '😂', '💯', '✨', '👏', '🤩', '❤️'];

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  void _add() {
    HapticFeedback.selectionClick();
    final prompt = _promptCtrl.text.trim();
    widget.controller.addLayer(
      EmojiSliderLayer(
        id: LayerUtils.generateUniqueId('slider'),
        prompt: prompt.isEmpty ? 'How much?' : prompt,
        emoji: _emoji,
        style: _style,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final preview = EmojiSliderLayer(
      id: 'preview',
      prompt: _promptCtrl.text.trim().isEmpty ? 'How much?' : _promptCtrl.text.trim(),
      emoji: _emoji,
      value: 0.65,
      style: _style,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Emoji Slider', style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        Center(child: _EmojiSliderCard(layer: preview)),
        const SizedBox(height: 16),
        WidgetSheetInput(
          controller: _promptCtrl,
          hintText: 'Ask a rating question',
          autofocus: true,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _add(),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _emojis.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final e = _emojis[idx];
              final selected = _emoji == e;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _emoji = e);
                },
                child: AnimatedContainer(
                  duration: StoryDesignTokens.motionMicro,
                  width: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? StoryDesignTokens.azure : StoryDesignTokens.graphite,
                    borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
                    border: selected ? null : StoryDesignTokens.hairlineBorder(0.08),
                  ),
                  child: Text(e, style: const TextStyle(fontSize: 20)),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        WidgetStyleSelector(
          value: _style,
          onChanged: (s) => setState(() => _style = s),
        ),
        const SizedBox(height: 16),
        GlassPillButton(
          label: 'Add Slider',
          primary: true,
          height: 46,
          onPressed: _add,
        ),
      ],
    );
  }
}
