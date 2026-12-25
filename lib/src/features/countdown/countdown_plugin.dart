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
import 'countdown_layer.dart';

class CountdownPlugin extends EditorPlugin {
  const CountdownPlugin()
      : super(id: 'countdown', name: 'Countdown', icon: LucideIcons.hourglass);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.countdown};

  @override
  Set<String> get supportedWidgetTypes => const {'countdown'};

  @override
  EditorLayer createLayer() => CountdownLayer(id: '');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    return _CountdownCard(layer: layer as CountdownLayer);
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => (layer as CountdownLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) => CountdownLayer.fromJson(json);

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await showStoryWidgetSheet(
      context,
      controller,
      (_) => _CountdownPickerSheet(controller: controller),
    );
  }
}

class _CountdownCard extends StatefulWidget {
  final CountdownLayer layer;
  const _CountdownCard({required this.layer});

  @override
  State<_CountdownCard> createState() => _CountdownCardState();
}

class _CountdownCardState extends State<_CountdownCard> {
  Timer? _tickTimer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _syncAndSchedule();
  }

  @override
  void didUpdateWidget(covariant _CountdownCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layer.targetIso != widget.layer.targetIso) {
      _syncAndSchedule();
    }
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  void _syncAndSchedule() {
    _tickTimer?.cancel();
    final now = DateTime.now().toUtc();
    final target = DateTime.tryParse(widget.layer.targetIso)?.toUtc();
    final remainingMs = target == null ? 0 : target.difference(now).inMilliseconds;
    _remaining = widget.layer.remainingAt(now);
    if (remainingMs <= 0) return;

    final nextBoundaryMs = remainingMs % 1000;
    final delayMs = nextBoundaryMs == 0 ? 1000 : nextBoundaryMs;
    _tickTimer = Timer(Duration(milliseconds: delayMs + 8), () {
      if (!mounted) return;
      setState(_syncAndSchedule);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = StoryWidgetPalette.of(widget.layer.style);
    final isDone = _remaining == Duration.zero;
    final days = _remaining.inDays;
    final hours = _remaining.inHours.remainder(24);
    final mins = _remaining.inMinutes.remainder(60);
    final secs = _remaining.inSeconds.remainder(60);

    return StoryStickerCard(
      theme: widget.layer.style,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.layer.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: StoryDesignTokens.uiStyle(
              14,
              color: palette.foreground,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          if (isDone)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: palette.accent,
                borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
              ),
              child: Text(
                'Now',
                style: StoryDesignTokens.uiStyle(
                  14,
                  color: palette.accentForeground,
                  weight: FontWeight.w700,
                ),
              ),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (days > 0) ...[
                  _CountdownUnit(value: days, label: 'D', palette: palette),
                  const SizedBox(width: 6),
                ],
                _CountdownUnit(value: hours, label: 'H', palette: palette),
                const SizedBox(width: 6),
                _CountdownUnit(value: mins, label: 'M', palette: palette),
                const SizedBox(width: 6),
                _CountdownUnit(value: secs, label: 'S', palette: palette),
              ],
            ),
        ],
      ),
    );
  }
}

class _CountdownUnit extends StatelessWidget {
  final int value;
  final String label;
  final StoryWidgetPalette palette;

  const _CountdownUnit({
    required this.value,
    required this.label,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value.toString().padLeft(2, '0'),
            style: StoryDesignTokens.monoStyle(
              18,
              color: palette.foreground,
              weight: FontWeight.w700,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: StoryDesignTokens.monoStyle(
              9.5,
              color: palette.secondary,
              weight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownPickerSheet extends StatefulWidget {
  final StoryEditorController controller;
  const _CountdownPickerSheet({required this.controller});

  @override
  State<_CountdownPickerSheet> createState() => _CountdownPickerSheetState();
}

class _CountdownPickerSheetState extends State<_CountdownPickerSheet> {
  final _titleCtrl = TextEditingController();
  DateTime _targetLocal = DateTime.now().add(const Duration(days: 1));
  StoryWidgetTheme _style = StoryWidgetTheme.dark;

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetLocal.isAfter(now) ? _targetLocal : now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _targetLocal = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _targetLocal.hour,
        _targetLocal.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_targetLocal),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _targetLocal = DateTime(
        _targetLocal.year,
        _targetLocal.month,
        _targetLocal.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  void _add() {
    HapticFeedback.selectionClick();
    final title = _titleCtrl.text.trim();
    widget.controller.addLayer(
      CountdownLayer(
        id: LayerUtils.generateUniqueId('countdown'),
        title: title.isEmpty ? 'Countdown' : title,
        targetIso: _targetLocal.toUtc().toIso8601String(),
        style: _style,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final preview = CountdownLayer(
      id: 'preview',
      title: _titleCtrl.text.trim().isEmpty ? 'Countdown' : _titleCtrl.text.trim(),
      targetIso: _targetLocal.toUtc().toIso8601String(),
      style: _style,
    );
    final dateLabel =
        '${_targetLocal.day.toString().padLeft(2, '0')}/${_targetLocal.month.toString().padLeft(2, '0')}/${_targetLocal.year}';
    final timeLabel =
        '${_targetLocal.hour.toString().padLeft(2, '0')}:${_targetLocal.minute.toString().padLeft(2, '0')}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Countdown', style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        Center(child: _CountdownCard(layer: preview)),
        const SizedBox(height: 16),
        WidgetSheetInput(
          controller: _titleCtrl,
          hintText: 'Event name',
          autofocus: true,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _add(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: GlassPillButton(
                label: dateLabel,
                icon: LucideIcons.calendar,
                tier: GlassTier.thin,
                height: 44,
                mono: true,
                onPressed: _pickDate,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GlassPillButton(
                label: timeLabel,
                icon: LucideIcons.clock,
                tier: GlassTier.thin,
                height: 44,
                mono: true,
                onPressed: _pickTime,
              ),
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
          label: 'Add Countdown',
          primary: true,
          height: 46,
          onPressed: _add,
        ),
      ],
    );
  }
}
