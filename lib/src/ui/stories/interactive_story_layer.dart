import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/editor_layer.dart';
import '../../features/countdown/countdown_layer.dart';
import '../../features/emoji_slider/emoji_slider_layer.dart';
import '../../features/link/link_layer.dart';
import '../../features/location/location_layer.dart';
import '../../features/polls/polls_layer.dart';
import '../../features/question/question_layer.dart';
import '../../features/reaction/reaction_layer.dart';
import '../../plugins/editor_plugin.dart';
import '../../plugins/plugin_registry.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import '../../widgets/story_sticker_surface.dart';

/// Host callback payload emitted whenever a viewer interacts with a compiled
/// widget inside [StoryPreviewScreen] or [StoryViewerScreen].
class StoryWidgetInteraction {
  final String layerId;
  final String widgetType;
  final Map<String, dynamic> payload;

  const StoryWidgetInteraction({
    required this.layerId,
    required this.widgetType,
    this.payload = const {},
  });
}

/// Renders a single compiled [EditorLayer] at its exact [TransformData] pose
/// with real interactive controls for polls, questions, sliders, links,
/// locations, and countdowns.
class InteractiveStoryLayer extends StatelessWidget {
  final EditorLayer layer;
  final ValueChanged<StoryWidgetInteraction>? onInteraction;
  final ValueChanged<bool>? onPauseChanged;
  final ValueChanged<String>? onEmojiBurst;
  final ValueChanged<String>? onLinkTap;
  final ValueChanged<LocationLayer>? onLocationTap;
  final PluginRegistry? pluginRegistry;

  const InteractiveStoryLayer({
    super.key,
    required this.layer,
    this.onInteraction,
    this.onPauseChanged,
    this.onEmojiBurst,
    this.onLinkTap,
    this.onLocationTap,
    this.pluginRegistry,
  });

  @override
  Widget build(BuildContext context) {
    final l = layer;
    final activeRegistry = pluginRegistry ?? PluginRegistry.instance;
    final interactionCtx = StoryInteractionContext(
      onInteraction: onInteraction,
      onPauseChanged: onPauseChanged,
      onEmojiBurst: onEmojiBurst,
      onLinkTap: onLinkTap,
      onLocationTap: onLocationTap,
    );

    // Give plugins first chance to supply their own interactive Story View UI.
    final customInteractive = activeRegistry.buildInteractiveLayer(
      context,
      l,
      interactionCtx,
    );
    if (customInteractive != null) {
      return Transform(
        transform: l.transform.matrix,
        alignment: Alignment.center,
        child: customInteractive,
      );
    }

    final Widget child = switch (l) {
      PollsLayer poll => _InteractivePollCard(
          layer: poll,
          onVoted: (index, label) => onInteraction?.call(
            StoryWidgetInteraction(
              layerId: poll.id,
              widgetType: 'polls',
              payload: {'optionIndex': index, 'optionLabel': label},
            ),
          ),
        ),
      QuestionLayer q => _InteractiveQuestionCard(
          layer: q,
          onPauseChanged: onPauseChanged,
          onAnswered: (answer) => onInteraction?.call(
            StoryWidgetInteraction(
              layerId: q.id,
              widgetType: 'question',
              payload: {'answer': answer},
            ),
          ),
        ),
      EmojiSliderLayer s => _InteractiveSliderCard(
          layer: s,
          onPauseChanged: onPauseChanged,
          onReleased: (value) {
            onEmojiBurst?.call(s.emoji);
            onInteraction?.call(
              StoryWidgetInteraction(
                layerId: s.id,
                widgetType: 'emoji_slider',
                payload: {'value': value, 'emoji': s.emoji},
              ),
            );
          },
        ),
      ReactionLayer r => _InteractiveReactionButton(
          layer: r,
          onReact: () {
            onEmojiBurst?.call(r.emoji);
            onInteraction?.call(
              StoryWidgetInteraction(
                layerId: r.id,
                widgetType: 'reaction',
                payload: {'emoji': r.emoji},
              ),
            );
          },
        ),
      LinkLayer link => _InteractiveLinkPill(
          layer: link,
          onPauseChanged: onPauseChanged,
          onOpen: () {
            onLinkTap?.call(link.url);
            onInteraction?.call(
              StoryWidgetInteraction(
                layerId: link.id,
                widgetType: 'link',
                payload: {'url': link.url, 'label': link.displayLabel},
              ),
            );
          },
        ),
      LocationLayer loc => _InteractiveLocationPill(
          layer: loc,
          pluginRegistry: activeRegistry,
          onPauseChanged: onPauseChanged,
          onOpen: () {
            onLocationTap?.call(loc);
            onInteraction?.call(
              StoryWidgetInteraction(
                layerId: loc.id,
                widgetType: 'location',
                payload: {
                  'label': loc.label,
                  if (loc.latitude != null) 'latitude': loc.latitude,
                  if (loc.longitude != null) 'longitude': loc.longitude,
                },
              ),
            );
          },
        ),
      CountdownLayer cd => _InteractiveCountdownCard(
          layer: cd,
          pluginRegistry: pluginRegistry,
          onToggleRemind: (reminded) => onInteraction?.call(
            StoryWidgetInteraction(
              layerId: cd.id,
              widgetType: 'countdown',
              payload: {'reminded': reminded, 'title': cd.title},
            ),
          ),
        ),
      _ => IgnorePointer(
          child: (pluginRegistry ?? PluginRegistry.instance)
              .buildLayer(context, l),
        ),
    };

    return Transform(
      transform: l.transform.matrix,
      alignment: Alignment.center,
      child: child,
    );
  }
}

class _InteractivePollCard extends StatefulWidget {
  final PollsLayer layer;
  final void Function(int index, String label) onVoted;

  const _InteractivePollCard({required this.layer, required this.onVoted});

  @override
  State<_InteractivePollCard> createState() => _InteractivePollCardState();
}

class _InteractivePollCardState extends State<_InteractivePollCard> {
  int? _votedIndex;

  List<int> _percentagesFor(int selectedIndex) {
    final count = widget.layer.options.length;
    if (count == 0) return const [];
    // Deterministic baseline seeded cleanly from layer id + chosen vote so bars
    // always sum to exactly 100%.
    final seed = widget.layer.id.hashCode.abs();
    final weights = List<int>.generate(
      count,
      (i) => 12 + ((seed >> (i * 3)) & 0x1F) + (i == selectedIndex ? 28 : 0),
    );
    final total = weights.fold<int>(0, (a, b) => a + b);
    final pcts = weights.map((w) => (w * 100 ~/ total)).toList();
    final remainder = 100 - pcts.fold<int>(0, (a, b) => a + b);
    pcts[selectedIndex] += remainder;
    return pcts;
  }

  @override
  Widget build(BuildContext context) {
    final palette = StoryWidgetPalette.of(widget.layer.style);
    final voted = _votedIndex != null;
    final pcts = voted ? _percentagesFor(_votedIndex!) : null;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return StoryStickerCard(
      theme: widget.layer.style,
      width: 244,
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.layer.question,
            textAlign: TextAlign.center,
            style: StoryDesignTokens.uiStyle(
              15,
              color: palette.foreground,
              weight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < widget.layer.options.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_votedIndex != null) return; // Locked once answered.
                HapticFeedback.selectionClick();
                setState(() => _votedIndex = i);
                widget.onVoted(i, widget.layer.options[i]);
              },
              child: ClipRRect(
                borderRadius:
                    BorderRadius.circular(StoryDesignTokens.radiusControl),
                child: Container(
                  height: 38,
                  color: palette.surface,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (pcts != null)
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: pcts[i] / 100.0),
                          duration: disableAnimations
                              ? Duration.zero
                              : const Duration(milliseconds: 320),
                          curve: StoryDesignTokens.curveSheet,
                          builder: (_, value, _) => FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: value.clamp(0.0, 1.0),
                            child: ColoredBox(
                              color: i == _votedIndex
                                  ? palette.accent
                                  : palette.accent.withValues(alpha: 0.18),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            if (voted && i == _votedIndex) ...[
                              Icon(
                                LucideIcons.check,
                                size: 13,
                                color: palette.accentForeground,
                              ),
                              const SizedBox(width: 5),
                            ],
                            Expanded(
                              child: Text(
                                widget.layer.options[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: voted ? TextAlign.left : TextAlign.center,
                                style: StoryDesignTokens.uiStyle(
                                  13,
                                  color: (voted && i == _votedIndex)
                                      ? palette.accentForeground
                                      : palette.foreground,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (pcts != null)
                              Text(
                                '${pcts[i]}%',
                                style: StoryDesignTokens.monoStyle(
                                  11.5,
                                  color: (i == _votedIndex && pcts[i] >= 88)
                                      ? palette.accentForeground
                                      : palette.foreground,
                                  weight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InteractiveQuestionCard extends StatefulWidget {
  final QuestionLayer layer;
  final ValueChanged<bool>? onPauseChanged;
  final ValueChanged<String> onAnswered;

  const _InteractiveQuestionCard({
    required this.layer,
    required this.onPauseChanged,
    required this.onAnswered,
  });

  @override
  State<_InteractiveQuestionCard> createState() =>
      _InteractiveQuestionCardState();
}

class _InteractiveQuestionCardState extends State<_InteractiveQuestionCard> {
  bool _sent = false;

  Future<void> _openComposer() async {
    if (_sent) return; // Locked once answered.
    HapticFeedback.selectionClick();
    widget.onPauseChanged?.call(true);
    String? submitted;
    try {
      submitted = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _QuestionComposerSheet(
          prompt: widget.layer.prompt,
          hint: widget.layer.hint,
        ),
      );
    } finally {
      widget.onPauseChanged?.call(false);
    }
    if (submitted != null && submitted.isNotEmpty && mounted) {
      HapticFeedback.mediumImpact();
      widget.onAnswered(submitted);
      setState(() => _sent = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StoryWidgetPalette.of(widget.layer.style);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openComposer,
      child: StoryStickerCard(
        theme: widget.layer.style,
        width: 248,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _sent ? LucideIcons.check : LucideIcons.messageCircle,
                    size: 13,
                    color: widget.layer.style == StoryWidgetTheme.accent
                        ? Colors.white
                        : (_sent ? StoryDesignTokens.success : palette.accent),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.layer.prompt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: StoryDesignTokens.uiStyle(
                      15,
                      color: palette.foreground,
                      weight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: _sent
                    ? StoryDesignTokens.success.withValues(alpha: 0.14)
                    : palette.surface,
                borderRadius:
                    BorderRadius.circular(StoryDesignTokens.radiusControl),
              ),
              child: Text(
                _sent ? 'Sent' : widget.layer.hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: StoryDesignTokens.uiStyle(
                  13,
                  color: _sent ? StoryDesignTokens.success : palette.secondary,
                  weight: _sent ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestionComposerSheet extends StatefulWidget {
  final String prompt;
  final String hint;

  const _QuestionComposerSheet({required this.prompt, required this.hint});

  @override
  State<_QuestionComposerSheet> createState() => _QuestionComposerSheetState();
}

class _QuestionComposerSheetState extends State<_QuestionComposerSheet> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    return StoryModalSheet(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        22 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.prompt,
            style: StoryDesignTokens.uiStyle(16, weight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          WidgetSheetInput(
            controller: _ctrl,
            hintText: widget.hint,
            autofocus: true,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 14),
          GlassPillButton(
            label: 'Send',
            primary: true,
            height: 44,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

class _InteractiveSliderCard extends StatefulWidget {
  final EmojiSliderLayer layer;
  final ValueChanged<bool>? onPauseChanged;
  final ValueChanged<double> onReleased;

  const _InteractiveSliderCard({
    required this.layer,
    required this.onPauseChanged,
    required this.onReleased,
  });

  @override
  State<_InteractiveSliderCard> createState() => _InteractiveSliderCardState();
}

class _InteractiveSliderCardState extends State<_InteractiveSliderCard> {
  late double _value = widget.layer.value;
  bool _dragging = false;
  bool _locked = false;

  void _updateFromDx(double dx, double trackWidth) {
    if (trackWidth <= 0 || _locked) return;
    final next = (dx / trackWidth).clamp(0.0, 1.0);
    if ((next == 0.0 && _value != 0.0) || (next == 1.0 && _value != 1.0)) {
      HapticFeedback.selectionClick();
    }
    setState(() => _value = next);
  }

  void _finishDrag() {
    if (_locked) return;
    widget.onPauseChanged?.call(false);
    HapticFeedback.mediumImpact();
    setState(() {
      _dragging = false;
      _locked = true;
    });
    widget.onReleased(_value);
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
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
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
                ),
                if (_locked) ...[
                  const SizedBox(width: 6),
                  Text(
                    '${(_value * 100).round()}%',
                    style: StoryDesignTokens.monoStyle(
                      11.5,
                      color: widget.layer.style == StoryWidgetTheme.accent
                          ? Colors.white
                          : palette.accent,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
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
                onHorizontalDragStart: _locked
                    ? null
                    : (d) {
                        widget.onPauseChanged?.call(true);
                        setState(() => _dragging = true);
                        _updateFromDx(
                          d.localPosition.dx - thumbSize / 2,
                          usableWidth,
                        );
                      },
                onHorizontalDragUpdate: _locked
                    ? null
                    : (d) => _updateFromDx(
                          d.localPosition.dx - thumbSize / 2,
                          usableWidth,
                        ),
                onHorizontalDragEnd: _locked ? null : (_) => _finishDrag(),
                onHorizontalDragCancel: _locked
                    ? null
                    : () {
                        widget.onPauseChanged?.call(false);
                        setState(() => _dragging = false);
                      },
                child: SizedBox(
                  height: 36,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(
                            StoryDesignTokens.radiusPill,
                          ),
                        ),
                      ),
                      Container(
                        width: (left + thumbSize / 2)
                            .clamp(8.0, constraints.maxWidth),
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: BorderRadius.circular(
                            StoryDesignTokens.radiusPill,
                          ),
                        ),
                      ),
                      Positioned(
                        left: left,
                        child: AnimatedScale(
                          scale: _dragging ? 1.26 : 1.0,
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

class _InteractiveReactionButton extends StatefulWidget {
  final ReactionLayer layer;
  final VoidCallback onReact;

  const _InteractiveReactionButton({
    required this.layer,
    required this.onReact,
  });

  @override
  State<_InteractiveReactionButton> createState() =>
      _InteractiveReactionButtonState();
}

class _InteractiveReactionButtonState
    extends State<_InteractiveReactionButton> {
  double _scale = 1.0;

  void _trigger() {
    HapticFeedback.lightImpact();
    setState(() => _scale = 0.84);
    Future.delayed(const Duration(milliseconds: 90), () {
      if (mounted) setState(() => _scale = 1.12);
      Future.delayed(const Duration(milliseconds: 110), () {
        if (mounted) setState(() => _scale = 1.0);
      });
    });
    widget.onReact();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _trigger,
      child: AnimatedScale(
        scale: _scale,
        duration: StoryDesignTokens.motionMicro,
        curve: StoryDesignTokens.curveSpring,
        child: StoryStickerCard(
          theme: widget.layer.style,
          borderRadius: StoryDesignTokens.radiusPill,
          padding: EdgeInsets.zero,
          child: SizedBox(
            width: 58,
            height: 58,
            child: Center(
              child: Text(
                widget.layer.emoji,
                style: const TextStyle(fontSize: 28, height: 1.0),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InteractiveLinkPill extends StatelessWidget {
  final LinkLayer layer;
  final ValueChanged<bool>? onPauseChanged;
  final VoidCallback onOpen;

  const _InteractiveLinkPill({
    required this.layer,
    required this.onPauseChanged,
    required this.onOpen,
  });

  Future<void> _showSheet(BuildContext context) async {
    HapticFeedback.selectionClick();
    onPauseChanged?.call(true);
    bool copied = false;
    try {
      await showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) => StoryModalSheet(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.link2,
                      size: 16,
                      color: StoryDesignTokens.azureGlow,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        layer.displayLabel,
                        style: StoryDesignTokens.uiStyle(
                          15,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  layer.url,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: StoryDesignTokens.monoStyle(
                    11.5,
                    color: StoryDesignTokens.inkSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: GlassPillButton(
                        label: copied ? 'Copied' : 'Copy',
                        icon: copied ? LucideIcons.check : LucideIcons.copy,
                        height: 44,
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: layer.url));
                          HapticFeedback.lightImpact();
                          setSheetState(() => copied = true);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassPillButton(
                        label: 'Open',
                        primary: true,
                        icon: LucideIcons.externalLink,
                        height: 44,
                        onPressed: () {
                          Navigator.pop(ctx);
                          onOpen();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      onPauseChanged?.call(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StoryWidgetPalette.of(layer.style);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showSheet(context),
      child: StoryStickerCard(
        theme: layer.style,
        borderRadius: StoryDesignTokens.radiusPill,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: palette.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.link2,
                size: 13,
                color: layer.style == StoryWidgetTheme.accent
                    ? Colors.white
                    : palette.accent,
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                layer.displayLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: StoryDesignTokens.uiStyle(
                  13.5,
                  color: palette.foreground,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveLocationPill extends StatelessWidget {
  final LocationLayer layer;
  final PluginRegistry pluginRegistry;
  final ValueChanged<bool>? onPauseChanged;
  final VoidCallback onOpen;

  const _InteractiveLocationPill({
    required this.layer,
    required this.pluginRegistry,
    required this.onPauseChanged,
    required this.onOpen,
  });

  Future<void> _showSheet(BuildContext context) async {
    HapticFeedback.selectionClick();
    onPauseChanged?.call(true);
    try {
      await showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (ctx) => StoryModalSheet(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.mapPin,
                    size: 16,
                    color: StoryDesignTokens.azureGlow,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      layer.label,
                      style: StoryDesignTokens.uiStyle(
                        15,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (layer.latitude != null && layer.longitude != null) ...[
                const SizedBox(height: 6),
                Text(
                  '${layer.latitude!.toStringAsFixed(4)}, ${layer.longitude!.toStringAsFixed(4)}',
                  style: StoryDesignTokens.monoStyle(
                    11.5,
                    color: StoryDesignTokens.inkSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              GlassPillButton(
                label: 'Copy location',
                primary: true,
                icon: LucideIcons.copy,
                height: 44,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: layer.label));
                  HapticFeedback.lightImpact();
                  Navigator.pop(ctx);
                  onOpen();
                },
              ),
            ],
          ),
        ),
      );
    } finally {
      onPauseChanged?.call(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showSheet(context),
      child: pluginRegistry.buildLayer(context, layer),
    );
  }
}

class _InteractiveCountdownCard extends StatefulWidget {
  final CountdownLayer layer;
  final PluginRegistry? pluginRegistry;
  final ValueChanged<bool> onToggleRemind;

  const _InteractiveCountdownCard({
    required this.layer,
    required this.onToggleRemind,
    this.pluginRegistry,
  });

  @override
  State<_InteractiveCountdownCard> createState() =>
      _InteractiveCountdownCardState();
}

class _InteractiveCountdownCardState extends State<_InteractiveCountdownCard> {
  bool _reminded = false;

  @override
  Widget build(BuildContext context) {
    final card = (widget.pluginRegistry ?? PluginRegistry.instance)
        .buildLayer(context, widget.layer);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _reminded = !_reminded);
        widget.onToggleRemind(_reminded);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          card,
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: StoryDesignTokens.motionMicro,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _reminded
                  ? StoryDesignTokens.azure
                  : Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
              border: StoryDesignTokens.hairlineBorder(0.14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _reminded ? LucideIcons.bellRing : LucideIcons.bell,
                  size: 11,
                  color: Colors.white,
                ),
                const SizedBox(width: 5),
                Text(
                  _reminded ? 'Reminder on' : 'Remind me',
                  style: StoryDesignTokens.uiStyle(
                    10.5,
                    color: Colors.white,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
