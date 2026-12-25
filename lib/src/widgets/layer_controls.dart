import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class LayerControls extends StatelessWidget {
  final VoidCallback onDelete;
  final VoidCallback onBringToFront;

  const LayerControls({
    super.key,
    required this.onDelete,
    required this.onBringToFront,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(LucideIcons.trash2, color: Colors.redAccent),
          onPressed: onDelete,
        ),
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(LucideIcons.bringToFront, color: Colors.white),
          onPressed: onBringToFront,
        ),
      ],
    );
  }
}
