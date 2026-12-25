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
import 'timer_layer.dart';

class TimerPlugin extends EditorPlugin {
  const TimerPlugin()
      : super(id: 'timer', name: 'Timer', icon: LucideIcons.timer);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.timer};

  @override
  Set<String> get supportedWidgetTypes => const {'timer'};

  @override
  EditorLayer createLayer() => TimerLayer(id: '', durationSeconds: 60);

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    return _TimerLayerView(layer: layer as TimerLayer);
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) =>
      (layer as TimerLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) =>
      TimerLayer.fromJson(json);

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await showStoryWidgetSheet(
      context,
      controller,
      (_) => _TimerPickerSheet(controller: controller),
    );
  }
}

class _TimerLayerView extends StatefulWidget {
  final TimerLayer layer;
  const _TimerLayerView({required this.layer});

  @override
  State<_TimerLayerView> createState() => _TimerLayerViewState();
}

class _TimerLayerViewState extends State<_TimerLayerView> {
  Timer? _tickTimer;
  late Duration _remaining;
  late double _progress;

  @override
  void initState() {
    super.initState();
    _syncAndSchedule();
  }

  @override
  void didUpdateWidget(covariant _TimerLayerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layer.endsAt != widget.layer.endsAt ||
        oldWidget.layer.durationSeconds != widget.layer.durationSeconds) {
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
    final target = DateTime.tryParse(widget.layer.endsAt)?.toUtc();
    final remainingMs = target == null ? 0 : target.difference(now).inMilliseconds;
    _remaining = widget.layer.remainingAt(now);
    _progress = widget.layer.progressAt(now);

    if (remainingMs <= 0) return;
    // Align the next tick to the exact whole-second boundary to eliminate drift.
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
    final display = isDone
        ? 'Done'
        : TimerLayer.formatDuration(_remaining, compact: widget.layer.durationSeconds < 3600);

    return StoryStickerCard(
      theme: widget.layer.style,
      borderRadius: StoryDesignTokens.radiusCard,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.layer.label.isNotEmpty) ...[
            Text(
              widget.layer.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StoryDesignTokens.uiStyle(
                11.5,
                color: palette.secondary,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
          ],
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isDone ? LucideIcons.checkCircle2 : LucideIcons.timer,
                size: 18,
                color: widget.layer.style == StoryWidgetTheme.accent
                    ? Colors.white
                    : (isDone ? StoryDesignTokens.friends : palette.accent),
              ),
              const SizedBox(width: 8),
              Text(
                display,
                style: StoryDesignTokens.monoStyle(
                  24,
                  color: palette.foreground,
                  weight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 118,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
              child: LinearProgressIndicator(
                value: _progress,
                minHeight: 4,
                backgroundColor: palette.surface,
                valueColor: AlwaysStoppedAnimation<Color>(
                  widget.layer.style == StoryWidgetTheme.accent
                      ? Colors.white
                      : (isDone ? StoryDesignTokens.friends : palette.accent),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerPickerSheet extends StatefulWidget {
  final StoryEditorController controller;
  const _TimerPickerSheet({required this.controller});

  @override
  State<_TimerPickerSheet> createState() => _TimerPickerSheetState();
}

class _TimerPickerSheetState extends State<_TimerPickerSheet> {
  final TextEditingController _labelCtrl = TextEditingController();
  int _hours = 0;
  int _minutes = 1;
  int _seconds = 0;
  StoryWidgetTheme _style = StoryWidgetTheme.dark;

  static const _presets = <(String, int)>[
    ('15s', 15),
    ('30s', 30),
    ('1m', 60),
    ('5m', 300),
    ('1h', 3600),
  ];

  int get _totalSeconds => (_hours * 3600) + (_minutes * 60) + _seconds;

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(int totalSeconds) {
    HapticFeedback.selectionClick();
    setState(() {
      _hours = totalSeconds ~/ 3600;
      _minutes = (totalSeconds % 3600) ~/ 60;
      _seconds = totalSeconds % 60;
    });
  }

  void _add() {
    if (_totalSeconds <= 0) return;
    HapticFeedback.selectionClick();
    widget.controller.addLayer(
      TimerLayer(
        id: LayerUtils.generateUniqueId('timer'),
        durationSeconds: _totalSeconds,
        label: _labelCtrl.text.trim(),
        style: _style,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Timer', style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        // Quick presets
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, secs) in _presets)
              GestureDetector(
                onTap: () => _applyPreset(secs),
                child: AnimatedContainer(
                  duration: StoryDesignTokens.motionMicro,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: _totalSeconds == secs
                        ? StoryDesignTokens.azure
                        : StoryDesignTokens.graphite,
                    borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                    border: _totalSeconds == secs
                        ? null
                        : StoryDesignTokens.hairlineBorder(0.08),
                  ),
                  child: Text(
                    label,
                    style: StoryDesignTokens.monoStyle(
                      12.5,
                      color: _totalSeconds == secs
                          ? Colors.white
                          : StoryDesignTokens.inkSecondary,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        // H / M / S steppers
        Row(
          children: [
            Expanded(
              child: _UnitStepper(
                label: 'HRS',
                value: _hours,
                max: 23,
                onChanged: (v) => setState(() => _hours = v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _UnitStepper(
                label: 'MIN',
                value: _minutes,
                max: 59,
                onChanged: (v) => setState(() => _minutes = v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _UnitStepper(
                label: 'SEC',
                value: _seconds,
                max: 59,
                onChanged: (v) => setState(() => _seconds = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        WidgetSheetInput(
          controller: _labelCtrl,
          hintText: 'Label (optional)',
          onSubmitted: (_) => _add(),
        ),
        const SizedBox(height: 12),
        WidgetStyleSelector(
          value: _style,
          onChanged: (s) => setState(() => _style = s),
        ),
        const SizedBox(height: 16),
        GlassPillButton(
          label: 'Add Timer',
          primary: true,
          height: 46,
          onPressed: _totalSeconds > 0 ? _add : null,
        ),
      ],
    );
  }
}

class _UnitStepper extends StatelessWidget {
  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  const _UnitStepper({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: StoryDesignTokens.graphite,
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusTile),
        border: StoryDesignTokens.hairlineBorder(0.08),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(value >= max ? 0 : value + 1);
            },
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(LucideIcons.chevronUp, size: 18, color: StoryDesignTokens.inkSecondary),
            ),
          ),
          Text(
            value.toString().padLeft(2, '0'),
            style: StoryDesignTokens.monoStyle(22, color: Colors.white, weight: FontWeight.w700),
          ),
          Text(
            label,
            style: StoryDesignTokens.monoStyle(9.5, color: StoryDesignTokens.inkMuted),
          ),
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(value <= 0 ? max : value - 1);
            },
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(LucideIcons.chevronDown, size: 18, color: StoryDesignTokens.inkSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
