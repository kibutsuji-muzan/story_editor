import 'dart:async';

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
import 'datetime_layer.dart';

class DateTimePlugin extends EditorPlugin {
  const DateTimePlugin()
      : super(id: 'datetime', name: 'Date & Time', icon: LucideIcons.calendarClock);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.dateTime};

  @override
  Set<String> get supportedWidgetTypes => const {'datetime', 'date', 'clock'};

  @override
  EditorLayer createLayer() => DateTimeLayer(id: '');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    return _DateTimeLayerView(layer: layer as DateTimeLayer);
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => (layer as DateTimeLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) => DateTimeLayer.fromJson(json);

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await showStoryWidgetSheet(
      context,
      controller,
      (_) => _DateTimePickerSheet(controller: controller),
    );
  }
}

class _DateTimeLayerView extends StatefulWidget {
  final DateTimeLayer layer;
  const _DateTimeLayerView({required this.layer});

  @override
  State<_DateTimeLayerView> createState() => _DateTimeLayerViewState();
}

class _DateTimeLayerViewState extends State<_DateTimeLayerView> {
  Timer? _minuteTimer;

  @override
  void initState() {
    super.initState();
    _scheduleIfLive();
  }

  @override
  void didUpdateWidget(covariant _DateTimeLayerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layer.isLive != widget.layer.isLive) {
      _scheduleIfLive();
    }
  }

  @override
  void dispose() {
    _minuteTimer?.cancel();
    super.dispose();
  }

  void _scheduleIfLive() {
    _minuteTimer?.cancel();
    if (!widget.layer.isLive) return;
    final now = DateTime.now();
    final waitSeconds = (60 - now.second).clamp(1, 60);
    _minuteTimer = Timer(Duration(seconds: waitSeconds), () {
      if (!mounted) return;
      setState(_scheduleIfLive);
    });
  }

  @override
  Widget build(BuildContext context) {
    final dt = widget.layer.resolvedTime;
    final palette = StoryWidgetPalette.of(widget.layer.style);

    return switch (widget.layer.format) {
      DateTimeStampFormat.clock => StoryStickerCard(
          theme: widget.layer.style,
          borderRadius: StoryDesignTokens.radiusCard,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Text(
            DateTimeLayer.formatTime(dt),
            style: StoryDesignTokens.monoStyle(
              30,
              color: palette.foreground,
              weight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
        ),
      DateTimeStampFormat.datePill => StoryStickerCard(
          theme: widget.layer.style,
          borderRadius: StoryDesignTokens.radiusPill,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.calendar,
                size: 14,
                color: widget.layer.style == StoryWidgetTheme.accent
                    ? Colors.white
                    : palette.accent,
              ),
              const SizedBox(width: 8),
              Text(
                '${DateTimeLayer.formatDay(dt)} ${DateTimeLayer.formatMonth(dt)} · ${DateTimeLayer.formatTime(dt)}',
                style: StoryDesignTokens.monoStyle(
                  13,
                  color: palette.foreground,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      DateTimeStampFormat.calendarCard => StoryStickerCard(
          theme: widget.layer.style,
          borderRadius: StoryDesignTokens.radiusTile,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${DateTimeLayer.formatWeekday(dt)} · ${DateTimeLayer.formatMonth(dt)}',
                style: StoryDesignTokens.monoStyle(
                  10.5,
                  color: widget.layer.style == StoryWidgetTheme.accent
                      ? Colors.white.withValues(alpha: 0.85)
                      : palette.accent,
                  weight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                DateTimeLayer.formatDay(dt),
                style: StoryDesignTokens.monoStyle(
                  30,
                  color: palette.foreground,
                  weight: FontWeight.w700,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
    };
  }
}

class _DateTimePickerSheet extends StatefulWidget {
  final StoryEditorController controller;
  const _DateTimePickerSheet({required this.controller});

  @override
  State<_DateTimePickerSheet> createState() => _DateTimePickerSheetState();
}

class _DateTimePickerSheetState extends State<_DateTimePickerSheet> {
  DateTimeStampFormat _format = DateTimeStampFormat.clock;
  StoryWidgetTheme _style = StoryWidgetTheme.dark;
  bool _isLive = true;

  void _add() {
    HapticFeedback.selectionClick();
    widget.controller.addLayer(
      DateTimeLayer(
        id: LayerUtils.generateUniqueId('datetime'),
        format: _format,
        isLive: _isLive,
        style: _style,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final preview = DateTimeLayer(
      id: 'preview',
      format: _format,
      isLive: _isLive,
      style: _style,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Date & Time', style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        Center(child: _DateTimeLayerView(layer: preview)),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final fmt in DateTimeStampFormat.values) ...[
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: fmt == DateTimeStampFormat.calendarCard ? 0 : 8,
                  ),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _format = fmt);
                    },
                    child: AnimatedContainer(
                      duration: StoryDesignTokens.motionMicro,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _format == fmt
                            ? StoryDesignTokens.azure
                            : StoryDesignTokens.graphite,
                        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                        border: _format == fmt
                            ? null
                            : StoryDesignTokens.hairlineBorder(0.08),
                      ),
                      child: Text(
                        switch (fmt) {
                          DateTimeStampFormat.clock => 'Clock',
                          DateTimeStampFormat.datePill => 'Date pill',
                          DateTimeStampFormat.calendarCard => 'Calendar',
                        },
                        style: StoryDesignTokens.uiStyle(
                          12.5,
                          color: _format == fmt
                              ? Colors.white
                              : StoryDesignTokens.inkSecondary,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Live clock',
              style: StoryDesignTokens.uiStyle(14, color: StoryDesignTokens.inkSecondary),
            ),
            AmberToggle(
              value: _isLive,
              onChanged: (v) => setState(() => _isLive = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        WidgetStyleSelector(
          value: _style,
          onChanged: (s) => setState(() => _style = s),
        ),
        const SizedBox(height: 16),
        GlassPillButton(
          label: 'Add Stamp',
          primary: true,
          height: 46,
          onPressed: _add,
        ),
      ],
    );
  }
}
