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
import 'polls_layer.dart';

class PollsPlugin extends EditorPlugin {
  const PollsPlugin()
      : super(id: 'polls', name: 'Poll', icon: LucideIcons.barChart2);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.polls};

  @override
  Set<String> get supportedWidgetTypes => const {'polls', 'poll'};

  @override
  EditorLayer createLayer() => PollsLayer(id: '');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    final poll = layer as PollsLayer;
    final palette = StoryWidgetPalette.of(poll.style);

    return StoryStickerCard(
      theme: poll.style,
      width: 244,
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            poll.question,
            textAlign: TextAlign.center,
            style: StoryDesignTokens.uiStyle(
              15,
              color: palette.foreground,
              weight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < poll.options.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _PollOptionBar(
              label: poll.options[i],
              palette: palette,
              highlighted: i == 0,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) =>
      (layer as PollsLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) =>
      PollsLayer.fromJson(json);

  /// Opens the Poll creation sheet and optionally returns the created [PollsLayer].
  static Future<PollsLayer?> showPickerSheet(
    BuildContext context, {
    StoryEditorController? controller,
  }) async {
    PollsLayer? created;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StoryModalSheet(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _PollPickerSheet(
          controller: controller,
          onCreated: (layer) => created = layer,
        ),
      ),
    );
    return created;
  }

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await showStoryWidgetSheet(
      context,
      controller,
      (_) => _PollPickerSheet(controller: controller),
    );
  }
}

class _PollOptionBar extends StatelessWidget {
  final String label;
  final StoryWidgetPalette palette;
  final bool highlighted;

  const _PollOptionBar({
    required this.label,
    required this.palette,
    required this.highlighted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: highlighted ? palette.accent : palette.surface,
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: StoryDesignTokens.uiStyle(
          13.5,
          color: highlighted ? palette.accentForeground : palette.foreground,
          weight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _PollPickerSheet extends StatefulWidget {
  final StoryEditorController? controller;
  final ValueChanged<PollsLayer>? onCreated;
  const _PollPickerSheet({this.controller, this.onCreated});

  @override
  State<_PollPickerSheet> createState() => _PollPickerSheetState();
}

class _PollPickerSheetState extends State<_PollPickerSheet> {
  final _questionCtrl = TextEditingController();
  final List<TextEditingController> _optionCtrls = [
    TextEditingController(text: 'Yes'),
    TextEditingController(text: 'No'),
  ];
  StoryWidgetTheme _style = StoryWidgetTheme.light;

  @override
  void dispose() {
    _questionCtrl.dispose();
    for (final c in _optionCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _addOption() {
    if (_optionCtrls.length >= PollsLayer.maxOptions) return;
    HapticFeedback.selectionClick();
    setState(() => _optionCtrls.add(TextEditingController()));
  }

  void _removeOption(int index) {
    if (_optionCtrls.length <= PollsLayer.minOptions) return;
    HapticFeedback.selectionClick();
    setState(() {
      final removed = _optionCtrls.removeAt(index);
      removed.dispose();
    });
  }

  void _add() {
    final q = _questionCtrl.text.trim();
    final opts = _optionCtrls
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    HapticFeedback.selectionClick();
    final layer = PollsLayer(
      id: LayerUtils.generateUniqueId('polls'),
      question: q.isEmpty ? 'What do you think?' : q,
      options: opts.length >= PollsLayer.minOptions ? opts : null,
      option1: opts.isNotEmpty ? opts.first : 'Yes',
      option2: opts.length > 1 ? opts[1] : 'No',
      style: _style,
    );
    widget.controller?.addLayer(layer);
    widget.onCreated?.call(layer);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final canAddMore = _optionCtrls.length < PollsLayer.maxOptions;
    final canRemove = _optionCtrls.length > PollsLayer.minOptions;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Poll',
            style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          WidgetSheetInput(
            controller: _questionCtrl,
            hintText: 'Ask a question',
            autofocus: true,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < _optionCtrls.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: WidgetSheetInput(
                    controller: _optionCtrls[i],
                    hintText: 'Option ${i + 1}',
                    textInputAction: i == _optionCtrls.length - 1
                        ? TextInputAction.done
                        : TextInputAction.next,
                    onSubmitted:
                        i == _optionCtrls.length - 1 ? (_) => _add() : null,
                  ),
                ),
                if (canRemove) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => _removeOption(i),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: StoryDesignTokens.graphite,
                        borderRadius: BorderRadius.circular(
                          StoryDesignTokens.radiusControl,
                        ),
                      ),
                      child: const Icon(
                        LucideIcons.x,
                        size: 15,
                        color: StoryDesignTokens.inkSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
          if (canAddMore) ...[
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _addOption,
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: StoryDesignTokens.graphite,
                  borderRadius: BorderRadius.circular(
                    StoryDesignTokens.radiusControl,
                  ),
                  border: StoryDesignTokens.hairlineBorder(0.10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      LucideIcons.plus,
                      size: 15,
                      color: StoryDesignTokens.azureGlow,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Add option',
                      style: StoryDesignTokens.uiStyle(
                        13,
                        color: StoryDesignTokens.azureGlow,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          WidgetStyleSelector(
            value: _style,
            onChanged: (s) => setState(() => _style = s),
          ),
          const SizedBox(height: 16),
          GlassPillButton(
            label: 'Add Poll',
            primary: true,
            height: 46,
            onPressed: _add,
          ),
        ],
      ),
    );
  }
}
