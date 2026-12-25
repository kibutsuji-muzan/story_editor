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
import 'question_layer.dart';

class QuestionPlugin extends EditorPlugin {
  /// Optional host callback invoked when a viewer submits a question reply.
  static void Function(QuestionLayer layer, String answer)? onSubmitResponse;

  const QuestionPlugin()
      : super(id: 'question', name: 'Question', icon: LucideIcons.messageCircleQuestionMark);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.question};

  @override
  Set<String> get supportedWidgetTypes => const {'question', 'prompt'};

  @override
  EditorLayer createLayer() => QuestionLayer(id: '');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    final q = layer as QuestionLayer;
    final palette = StoryWidgetPalette.of(q.style);

    return StoryStickerCard(
      theme: q.style,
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
                  LucideIcons.messageCircle,
                  size: 13,
                  color: q.style == StoryWidgetTheme.accent ? Colors.white : palette.accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  q.prompt,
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
              color: palette.surface,
              borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
            ),
            child: Text(
              q.hint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StoryDesignTokens.uiStyle(
                13,
                color: palette.secondary,
                weight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => (layer as QuestionLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) => QuestionLayer.fromJson(json);

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await showStoryWidgetSheet(
      context,
      controller,
      (_) => _QuestionPickerSheet(controller: controller),
    );
  }
}

class _QuestionPickerSheet extends StatefulWidget {
  final StoryEditorController controller;
  const _QuestionPickerSheet({required this.controller});

  @override
  State<_QuestionPickerSheet> createState() => _QuestionPickerSheetState();
}

class _QuestionPickerSheetState extends State<_QuestionPickerSheet> {
  final _promptCtrl = TextEditingController();
  final _hintCtrl = TextEditingController();
  StoryWidgetTheme _style = StoryWidgetTheme.light;

  @override
  void dispose() {
    _promptCtrl.dispose();
    _hintCtrl.dispose();
    super.dispose();
  }

  void _add() {
    final prompt = _promptCtrl.text.trim();
    final hint = _hintCtrl.text.trim();
    HapticFeedback.selectionClick();
    widget.controller.addLayer(
      QuestionLayer(
        id: LayerUtils.generateUniqueId('question'),
        prompt: prompt.isEmpty ? 'Ask me anything' : prompt,
        hint: hint.isEmpty ? 'Type something…' : hint,
        style: _style,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final preview = QuestionLayer(
      id: 'preview',
      prompt: _promptCtrl.text.trim().isEmpty ? 'Ask me anything' : _promptCtrl.text.trim(),
      hint: _hintCtrl.text.trim().isEmpty ? 'Type something…' : _hintCtrl.text.trim(),
      style: _style,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Question', style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        Center(child: const QuestionPlugin().buildLayer(context, preview)),
        const SizedBox(height: 16),
        WidgetSheetInput(
          controller: _promptCtrl,
          hintText: 'Ask me anything',
          autofocus: true,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        WidgetSheetInput(
          controller: _hintCtrl,
          hintText: 'Reply placeholder (optional)',
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _add(),
        ),
        const SizedBox(height: 12),
        WidgetStyleSelector(
          value: _style,
          onChanged: (s) => setState(() => _style = s),
        ),
        const SizedBox(height: 16),
        GlassPillButton(
          label: 'Add Question',
          primary: true,
          height: 46,
          onPressed: _add,
        ),
      ],
    );
  }
}
