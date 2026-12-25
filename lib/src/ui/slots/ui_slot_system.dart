import 'package:flutter/material.dart';

typedef SlotWidgetBuilder = Widget Function(BuildContext context);

/// Central system managing UI extension slots for addons and custom plugins.
class UISlotSystem extends ChangeNotifier {
  static final UISlotSystem instance = UISlotSystem();

  final Map<String, List<SlotWidgetBuilder>> _slots = {};

  void register(String slot, SlotWidgetBuilder builder) {
    _slots.putIfAbsent(slot, () => []).add(builder);
    notifyListeners();
  }

  void unregisterAll(String slot) {
    _slots.remove(slot);
    notifyListeners();
  }

  List<Widget> buildSlotWidgets(BuildContext context, String slot) {
    final builders = _slots[slot];
    if (builders == null || builders.isEmpty) return const [];
    return builders.map((b) => b(context)).toList();
  }

  bool hasWidgets(String slot) => _slots[slot]?.isNotEmpty ?? false;
}

/// Widget displaying all items registered in a given UI extension slot.
class UISlotView extends StatelessWidget {
  final String slot;
  final Axis direction;
  final double spacing;
  final Widget? fallback;

  const UISlotView({
    super.key,
    required this.slot,
    this.direction = Axis.horizontal,
    this.spacing = 8.0,
    this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: UISlotSystem.instance,
      builder: (context, _) {
        final widgets = UISlotSystem.instance.buildSlotWidgets(context, slot);
        if (widgets.isEmpty) {
          return fallback ?? const SizedBox.shrink();
        }

        if (direction == Axis.horizontal) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < widgets.length; i++) ...[
                if (i > 0) SizedBox(width: spacing),
                widgets[i],
              ],
            ],
          );
        } else {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < widgets.length; i++) ...[
                if (i > 0) SizedBox(height: spacing),
                widgets[i],
              ],
            ],
          );
        }
      },
    );
  }
}
