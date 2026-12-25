import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'sticker_layer.dart';

class StickerLayerWidget extends StatelessWidget {
  final StickerLayer layer;

  const StickerLayerWidget({super.key, required this.layer});

  @override
  Widget build(BuildContext context) {
    final value = layer.url.trim();
    final isNetwork = value.startsWith('http://') || value.startsWith('https://');
    final isSvg = value.toLowerCase().endsWith('.svg');

    if (isSvg) {
      return isNetwork
          ? SvgPicture.network(value, width: 120, height: 120)
          : SvgPicture.asset(value, width: 120, height: 120);
    }
    if (isNetwork) {
      return Image.network(
        value,
        fit: BoxFit.contain,
        width: 150,
        height: 150,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const Center(
            child: SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) =>
            const Icon(LucideIcons.imageOff, color: Colors.white, size: 40),
      );
    }
    if (value.startsWith('assets/') || value.contains('/')) {
      return Image.asset(
        value,
        fit: BoxFit.contain,
        width: 150,
        height: 150,
        errorBuilder: (context, error, stackTrace) =>
            const Icon(LucideIcons.imageOff, color: Colors.white, size: 40),
      );
    }
    // Emoji / short glyph stickers render directly as crisp text with tight hit bounds.
    return Text(
      value,
      textHeightBehavior: const TextHeightBehavior(
        applyHeightToFirstAscent: false,
        applyHeightToLastDescent: false,
      ),
      style: const TextStyle(
        fontSize: 72,
        height: 1.0,
        decoration: TextDecoration.none,
      ),
    );
  }
}
