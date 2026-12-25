import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/controllers/story_editor_controller.dart';
import '../../features/effects/effects_engine.dart';
import '../../features/filters/filter_pipeline.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';

/// Unified Filters & Effects modal sheet matching Penpot board `07 · Filters & Effects`.
class FiltersEffectsSheet extends StatefulWidget {
  final StoryEditorController controller;
  final int initialTab; // 0 = Filters, 1 = Effects

  const FiltersEffectsSheet({
    super.key,
    required this.controller,
    this.initialTab = 0,
  });

  static Future<void> show(
    BuildContext context,
    StoryEditorController controller, {
    int initialTab = 0,
  }) async {
    controller.setOverlayActive(true);
    try {
      await showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.35),
        builder: (_) => FiltersEffectsSheet(
          controller: controller,
          initialTab: initialTab,
        ),
      );
    } finally {
      controller.setOverlayActive(false);
    }
  }

  @override
  State<FiltersEffectsSheet> createState() => _FiltersEffectsSheetState();
}

class _FiltersEffectsSheetState extends State<FiltersEffectsSheet> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final filters = FilterPipeline.instance.allFilters;
    final effects = EffectsEngine.instance.allEffects;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final activeFilterId = widget.controller.activeFilterId ?? 'normal';
        final activeEffectId = widget.controller.activeEffectId ?? 'none';
        final intensity = widget.controller.filterIntensity;

        return StoryModalSheet(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header + animated Filters | Effects segmented toggle
              Row(
                children: [
                  Text(
                    'Color & Effects',
                    style: StoryDesignTokens.uiStyle(16, weight: FontWeight.w600),
                  ),
                  const Spacer(),
                  _SegmentedToggle(
                    index: _tab,
                    labels: const ['Filters', 'Effects'],
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Filter swatches row
              AnimatedSize(
                duration: StoryDesignTokens.motionStandard,
                curve: StoryDesignTokens.curveStandard,
                child: AnimatedSwitcher(
                  duration: StoryDesignTokens.motionMicro,
                  child: _tab == 0
                      ? Column(
                          key: const ValueKey('filters_tab'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: 78,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: filters.length,
                                separatorBuilder: (_, _) => const SizedBox(width: 12),
                                itemBuilder: (_, idx) {
                                  final filter = filters[idx];
                                  final selected = activeFilterId == filter.id;
                                  final c1 = filter.previewColor;
                                  return GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      widget.controller.setFilter(
                                        filter.id == 'normal' ? null : filter.id,
                                      );
                                    },
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AnimatedContainer(
                                          duration: StoryDesignTokens.motionMicro,
                                          width: 52,
                                          height: 52,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(18),
                                            color: c1,
                                            border: Border.all(
                                              color: selected
                                                  ? StoryDesignTokens.azure
                                                  : Colors.white.withValues(alpha: 0.14),
                                              width: selected ? 2.5 : 1,
                                            ),
                                          ),
                                          child: selected
                                              ? const Icon(
                                                  LucideIcons.check,
                                                  color: Colors.white,
                                                  size: 20,
                                                )
                                              : null,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          filter.name,
                                          style: StoryDesignTokens.uiStyle(
                                            10.5,
                                            color: selected
                                                ? StoryDesignTokens.azureGlow
                                                : StoryDesignTokens.inkSecondary,
                                            weight: selected
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'INTENSITY',
                                  style: StoryDesignTokens.monoStyle(
                                    10,
                                    color: StoryDesignTokens.inkMuted,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                                Text(
                                  '${(intensity * 100).round()}%',
                                  style: StoryDesignTokens.monoStyle(
                                    11,
                                    color: StoryDesignTokens.azureGlow,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 4,
                                activeTrackColor: StoryDesignTokens.azure,
                                inactiveTrackColor: StoryDesignTokens.slate,
                                thumbColor: Colors.white,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                                overlayColor: StoryDesignTokens.azure.withValues(alpha: 0.2),
                              ),
                              child: Slider(
                                value: intensity,
                                min: 0.0,
                                max: 1.0,
                                onChanged: widget.controller.setFilterIntensity,
                              ),
                            ),
                          ],
                        )
                      : _EffectsCarousel(
                          key: const ValueKey('effects_tab'),
                          effects: effects,
                          activeEffectId: activeEffectId,
                          onSelect: (id) => widget.controller.setEffect(id == 'none' ? null : id),
                        ),
                ),
              ),

              if (_tab == 0) ...[
                const SizedBox(height: 4),
                Text(
                  'OVERLAY EFFECTS',
                  style: StoryDesignTokens.monoStyle(
                    10,
                    color: StoryDesignTokens.inkMuted,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                _EffectsStrip(
                  effects: effects,
                  activeEffectId: activeEffectId,
                  onSelect: (id) => widget.controller.setEffect(id == 'none' ? null : id),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Glossy circular shutter-ring Effects carousel matching Penpot board `06b`.
class _EffectsCarousel extends StatelessWidget {
  final List<StoryEffect> effects;
  final String activeEffectId;
  final ValueChanged<String> onSelect;

  const _EffectsCarousel({
    super.key,
    required this.effects,
    required this.activeEffectId,
    required this.onSelect,
  });

  static const _swatches = <Color>[
    Color(0xFF586E87),
    Color(0xFFB87C64),
    Color(0xFF7C97B5),
    Color(0xFFA26A85),
    Color(0xFF4D8A73),
    Color(0xFF8C7552),
  ];

  @override
  Widget build(BuildContext context) {
    final activeEffect = effects.firstWhere(
      (e) => e.id == activeEffectId,
      orElse: () => effects.first,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LiquidGlassSurface(
          tier: GlassTier.thin,
          borderRadius: 36,
          height: 88,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          useBlur: false,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: effects.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, idx) {
              final effect = effects[idx];
              final selected = effect.id == activeEffectId;
              final tint = _swatches[idx % _swatches.length];
              return Center(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onSelect(effect.id);
                  },
                  child: AnimatedContainer(
                    duration: StoryDesignTokens.motionStandard,
                    curve: StoryDesignTokens.curveSheet,
                    width: selected ? 68 : 50,
                    height: selected ? 68 : 50,
                    padding: EdgeInsets.all(selected ? 4 : 0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.24),
                        width: selected ? 2.5 : 1,
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tint.withValues(alpha: 0.85),
                      ),
                      child: Icon(
                        effect.id == 'none' ? LucideIcons.ban : effect.icon,
                        size: selected ? 24 : 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Text(
          activeEffect.name,
          style: StoryDesignTokens.uiStyle(14, weight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _EffectsStrip extends StatelessWidget {
  final List<StoryEffect> effects;
  final String activeEffectId;
  final ValueChanged<String> onSelect;

  const _EffectsStrip({
    required this.effects,
    required this.activeEffectId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: effects.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, idx) {
          final effect = effects[idx];
          final selected = activeEffectId == effect.id;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(effect.id);
            },
            child: AnimatedContainer(
              duration: StoryDesignTokens.motionMicro,
              width: 64,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: selected ? StoryDesignTokens.azureSoft : StoryDesignTokens.graphite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected
                      ? StoryDesignTokens.azure.withValues(alpha: 0.85)
                      : Colors.white.withValues(alpha: 0.09),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    effect.icon,
                    size: 18,
                    color: selected
                        ? StoryDesignTokens.azureGlow
                        : StoryDesignTokens.inkSecondary,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    effect.name.split(' ').first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StoryDesignTokens.uiStyle(
                      10,
                      color: selected
                          ? StoryDesignTokens.azureGlow
                          : StoryDesignTokens.inkSecondary,
                      weight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SegmentedToggle extends StatelessWidget {
  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  const _SegmentedToggle({
    required this.index,
    required this.labels,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 152,
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: StoryDesignTokens.graphite,
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
        border: StoryDesignTokens.hairlineBorder(0.08),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: StoryDesignTokens.motionStandard,
            curve: StoryDesignTokens.curveSpring,
            alignment: index == 0 ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(
                decoration: BoxDecoration(
                  color: StoryDesignTokens.glassColor(GlassTier.light),
                  borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                ),
              ),
            ),
          ),
          Row(
            children: List.generate(labels.length, (i) {
              final active = i == index;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(i);
                  },
                  child: Center(
                    child: Text(
                      labels[i],
                      style: StoryDesignTokens.uiStyle(
                        12,
                        color: active
                            ? StoryDesignTokens.inkInverse
                            : StoryDesignTokens.inkSecondary,
                        weight: active ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
