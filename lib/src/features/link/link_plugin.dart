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
import 'link_layer.dart';

class LinkPlugin extends EditorPlugin {
  /// Optional host callback invoked when a viewer taps a link sticker during playback.
  static ValueChanged<LinkLayer>? onLinkTap;

  const LinkPlugin()
      : super(id: 'link', name: 'Link', icon: LucideIcons.link);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.link};

  @override
  Set<String> get supportedWidgetTypes => const {'link'};

  @override
  EditorLayer createLayer() => LinkLayer(id: '', url: 'https://example.com');

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    final link = layer as LinkLayer;
    final palette = StoryWidgetPalette.of(link.style);

    return StoryStickerCard(
      theme: link.style,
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
              color: link.style == StoryWidgetTheme.accent ? Colors.white : palette.accent,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              link.displayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StoryDesignTokens.uiStyle(
                14,
                color: palette.foreground,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => (layer as LinkLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) => LinkLayer.fromJson(json);

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await showStoryWidgetSheet(
      context,
      controller,
      (_) => _LinkPickerSheet(controller: controller),
    );
  }
}

class _LinkPickerSheet extends StatefulWidget {
  final StoryEditorController controller;
  const _LinkPickerSheet({required this.controller});

  @override
  State<_LinkPickerSheet> createState() => _LinkPickerSheetState();
}

class _LinkPickerSheetState extends State<_LinkPickerSheet> {
  final _urlCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();
  StoryWidgetTheme _style = StoryWidgetTheme.light;
  String? _error;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  void _add() {
    final normalized = LinkLayer.normalizeUrl(_urlCtrl.text);
    if (normalized == null) {
      setState(() => _error = 'Enter a valid URL (e.g. example.com)');
      return;
    }
    HapticFeedback.selectionClick();
    widget.controller.addLayer(
      LinkLayer(
        id: LayerUtils.generateUniqueId('link'),
        url: normalized,
        label: _labelCtrl.text.trim(),
        style: _style,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final previewUrl = LinkLayer.normalizeUrl(_urlCtrl.text) ?? 'https://example.com';
    final previewLayer = LinkLayer(
      id: 'preview',
      url: previewUrl,
      label: _labelCtrl.text.trim(),
      style: _style,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Link', style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        Center(child: const LinkPlugin().buildLayer(context, previewLayer)),
        const SizedBox(height: 16),
        WidgetSheetInput(
          controller: _urlCtrl,
          hintText: 'URL (e.g. example.com)',
          autofocus: true,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _error = null),
        ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(
            _error!,
            style: StoryDesignTokens.uiStyle(12, color: StoryDesignTokens.danger),
          ),
        ],
        const SizedBox(height: 10),
        WidgetSheetInput(
          controller: _labelCtrl,
          hintText: 'Sticker text (optional)',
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
          label: 'Add Link',
          primary: true,
          height: 46,
          onPressed: _add,
        ),
      ],
    );
  }
}
