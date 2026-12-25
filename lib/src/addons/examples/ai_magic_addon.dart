import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../addon_api.dart';
import '../../core/models/media_source.dart';
import '../../features/text/text_layer.dart';
import '../../features/sticker/sticker_layer.dart';
import '../../tools/tool_registry.dart';

/// Example AI Addon: Proves how AI-powered tools (AI Backgrounds, Captions, Stickers)
/// seamlessly integrate through the Addon API.
class AIMagicAddon implements StoryEditorAddon {
  @override
  String get id => 'addon_ai_magic';

  @override
  String get name => 'AI Magic Suite';

  @override
  String get version => '1.0.0';

  @override
  String get description =>
      'Generative AI backgrounds, smart auto-captions, and AI sticker synthesis.';

  @override
  String get author => 'Google DeepMind Team';

  @override
  List<AddonPermission> get requestedPermissions => const [
        AddonPermission.editorRead,
        AddonPermission.editorWrite,
        AddonPermission.uiRegister,
      ];

  @override
  void initialize(AddonContext context) {
    ToolRegistry.instance.register(EditorTool(
      id: 'tool_ai_magic',
      name: 'AI Magic',
      icon: LucideIcons.sparkles,
      priority: 70,
      activate: (ctx, controller) {
        showModalBottomSheet(
          context: ctx,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (sheetCtx) => _AIMagicBottomSheet(
            onSelectBackground: (source) {
              controller.setBackground(source);
              Navigator.pop(sheetCtx);
            },
            onAddCaption: (text) {
              controller.addLayer(TextLayer(
                id: 'ai_caption_${DateTime.now().millisecondsSinceEpoch}',
                text: text,
                color: Colors.white,
              ));
              Navigator.pop(sheetCtx);
            },
            onAddSticker: (emoji) {
              controller.addLayer(StickerLayer(
                id: 'ai_sticker_${DateTime.now().millisecondsSinceEpoch}',
                url: emoji,
              ));
              Navigator.pop(sheetCtx);
            },
          ),
        );
      },
    ));
  }

  @override
  void destroy() {
    ToolRegistry.instance.unregister('tool_ai_magic');
  }
}

class _AIMagicBottomSheet extends StatelessWidget {
  final void Function(MediaSource source) onSelectBackground;
  final void Function(String text) onAddCaption;
  final void Function(String sticker) onAddSticker;

  const _AIMagicBottomSheet({
    required this.onSelectBackground,
    required this.onAddCaption,
    required this.onAddSticker,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Color(0xFF181824),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8A2387), Color(0xFFE94057), Color(0xFFF27121)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(LucideIcons.sparkles, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              const Text(
                'AI Magic Studio',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            '🎨 AI Background Generator',
            style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildBgCard(
                  title: 'Cyberpunk',
                  colors: [0xFF000428, 0xFF004E92],
                  onTap: () => onSelectBackground(
                    const AssetMediaSource('assets/img.jpg', type: MediaType.image),
                  ),
                ),
                _buildBgCard(
                  title: 'Sunset Neon',
                  colors: [0xFFFF512F, 0xFFDD2476],
                  onTap: () => onSelectBackground(
                    const AssetMediaSource('assets/img.jpg', type: MediaType.image),
                  ),
                ),
                _buildBgCard(
                  title: 'Cosmic Sky',
                  colors: [0xFF8A2387, 0xFFE94057],
                  onTap: () => onSelectBackground(
                    const AssetMediaSource('assets/img.jpg', type: MediaType.image),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '✍️ AI Smart Captions',
            style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildCaptionChip('Golden hour state of mind ✨', onAddCaption),
              _buildCaptionChip('Living in neon dreams 🌌', onAddCaption),
              _buildCaptionChip('Main character energy 🔥', onAddCaption),
              _buildCaptionChip('Made with story magic 🚀', onAddCaption),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            '✨ AI Synthesized Stickers',
            style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStickerBtn('🪐', onAddSticker),
              _buildStickerBtn('⚡', onAddSticker),
              _buildStickerBtn('🔮', onAddSticker),
              _buildStickerBtn('💎', onAddSticker),
              _buildStickerBtn('👾', onAddSticker),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildBgCard({
    required String title,
    required List<int> colors,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        width: 100,
        height: 70,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: colors.map((c) => Color(c)).toList(),
          ),
          border: Border.all(color: Colors.white24),
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildCaptionChip(String text, void Function(String) onTap) {
    return ActionChip(
      backgroundColor: const Color(0xFF2A2B3D),
      label: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
      onPressed: () => onTap(text),
    );
  }

  Widget _buildStickerBtn(String emoji, void Function(String) onTap) {
    return InkWell(
      onTap: () => onTap(emoji),
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2B3D),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white12),
        ),
        child: Text(emoji, style: const TextStyle(fontSize: 22)),
      ),
    );
  }
}
