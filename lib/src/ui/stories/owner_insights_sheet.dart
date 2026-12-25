import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import 'stories_home_screen.dart';

/// Compact bottom bar shown in [StoryViewMode.owner] with viewer count trigger
/// and author actions (Add / Save / Share / Delete).
class StoryOwnerDock extends StatelessWidget {
  final StoryOwnerInsights insights;
  final VoidCallback onOpenInsights;
  final VoidCallback? onAddMore;
  final VoidCallback? onSave;
  final VoidCallback? onShare;
  final VoidCallback? onDelete;

  const StoryOwnerDock({
    super.key,
    required this.insights,
    required this.onOpenInsights,
    this.onAddMore,
    this.onSave,
    this.onShare,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final previewCount = insights.viewers.length.clamp(0, 3);
    final totalViews = insights.viewCount > 0
        ? insights.viewCount
        : insights.viewers.length;

    return Row(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onOpenInsights();
          },
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: StoryDesignTokens.glassStrong,
              borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
              border: StoryDesignTokens.hairlineBorder(0.16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (previewCount > 0) ...[
                  SizedBox(
                    width: 18.0 + (previewCount - 1) * 12.0,
                    height: 22,
                    child: Stack(
                      children: [
                        for (int i = 0; i < previewCount; i++)
                          Positioned(
                            left: i * 12.0,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: StoryDesignTokens.graphite,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: StoryDesignTokens.obsidian,
                                  width: 1.5,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  insights.viewers[i].name.isNotEmpty
                                      ? insights.viewers[i].name[0].toUpperCase()
                                      : '?',
                                  style: StoryDesignTokens.uiStyle(
                                    9.5,
                                    color: StoryDesignTokens.inkPrimary,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else ...[
                  const Icon(
                    LucideIcons.eye,
                    size: 16,
                    color: StoryDesignTokens.inkPrimary,
                  ),
                  const SizedBox(width: 7),
                ],
                Text(
                  '$totalViews',
                  style: StoryDesignTokens.monoStyle(
                    12.5,
                    color: StoryDesignTokens.inkPrimary,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  LucideIcons.chevronUp,
                  size: 14,
                  color: StoryDesignTokens.inkSecondary,
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        if (onAddMore != null) ...[
          GlassCircleButton(
            icon: LucideIcons.plus,
            tooltip: 'Add story',
            size: 44,
            onPressed: onAddMore,
          ),
          const SizedBox(width: 8),
        ],
        if (onSave != null) ...[
          GlassCircleButton(
            icon: LucideIcons.download,
            tooltip: 'Save',
            size: 44,
            onPressed: onSave,
          ),
          const SizedBox(width: 8),
        ],
        if (onShare != null) ...[
          GlassCircleButton(
            icon: LucideIcons.share2,
            tooltip: 'Share',
            size: 44,
            onPressed: onShare,
          ),
          const SizedBox(width: 8),
        ],
        if (onDelete != null)
          GlassCircleButton(
            icon: LucideIcons.trash2,
            tooltip: 'Delete',
            size: 44,
            iconColor: StoryDesignTokens.danger,
            onPressed: onDelete,
          ),
      ],
    );
  }
}

/// Matte modal sheet displaying owner insights: KPI strip, Viewers list, and
/// per-widget response breakdowns (polls, questions, sliders, reactions).
class StoryOwnerInsightsSheet extends StatefulWidget {
  final StoryOwnerInsights insights;
  final VoidCallback? onDelete;

  const StoryOwnerInsightsSheet({
    super.key,
    required this.insights,
    this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    required StoryOwnerInsights insights,
    VoidCallback? onDelete,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.68,
        child: StoryOwnerInsightsSheet(insights: insights, onDelete: onDelete),
      ),
    );
  }

  @override
  State<StoryOwnerInsightsSheet> createState() =>
      _StoryOwnerInsightsSheetState();
}

class _StoryOwnerInsightsSheetState extends State<StoryOwnerInsightsSheet> {
  int _tab = 0; // 0 = Viewers, 1 = Responses

  @override
  Widget build(BuildContext context) {
    final ins = widget.insights;
    final totalViews =
        ins.viewCount > 0 ? ins.viewCount : ins.viewers.length;

    return StoryModalSheet(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
      child: Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              children: [
                Text(
                  'Activity',
                  style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600),
                ),
                const Spacer(),
                if (widget.onDelete != null)
                  IconButton(
                    tooltip: 'Delete story',
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onDelete?.call();
                    },
                    icon: const Icon(
                      LucideIcons.trash2,
                      size: 18,
                      color: StoryDesignTokens.danger,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // KPI row
            Row(
              children: [
                _KpiTile(
                  icon: LucideIcons.eye,
                  label: 'Views',
                  value: '$totalViews',
                ),
                const SizedBox(width: 8),
                _KpiTile(
                  icon: LucideIcons.heart,
                  label: 'Reactions',
                  value: '${ins.reactionCount}',
                ),
                const SizedBox(width: 8),
                _KpiTile(
                  icon: LucideIcons.messageCircle,
                  label: 'Replies',
                  value: '${ins.replyCount}',
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Segmented tabs: Viewers | Responses
            Container(
              height: 38,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: StoryDesignTokens.graphite,
                borderRadius:
                    BorderRadius.circular(StoryDesignTokens.radiusPill),
                border: StoryDesignTokens.hairlineBorder(0.08),
              ),
              child: Row(
                children: [
                  _segTab('Viewers', 0, ins.viewers.length),
                  _segTab('Responses', 1, ins.widgetResponses.length),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Tab body
            Expanded(
              child: AnimatedSwitcher(
                duration: StoryDesignTokens.motionStandard,
                child: _tab == 0
                    ? _buildViewersList(ins.viewers)
                    : _buildResponsesList(ins.widgetResponses),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segTab(String label, int index, int count) {
    final active = _tab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _tab = index);
        },
        child: AnimatedContainer(
          duration: StoryDesignTokens.motionMicro,
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
          ),
          alignment: Alignment.center,
          child: Text(
            count > 0 ? '$label · $count' : label,
            style: StoryDesignTokens.uiStyle(
              12.5,
              color: active
                  ? StoryDesignTokens.obsidian
                  : StoryDesignTokens.inkSecondary,
              weight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildViewersList(List<StoryViewerEntry> viewers) {
    if (viewers.isEmpty) {
      return Center(
        key: const ValueKey('viewers_empty'),
        child: Text(
          'No views yet',
          style: StoryDesignTokens.uiStyle(
            13.5,
            color: StoryDesignTokens.inkMuted,
            weight: FontWeight.w500,
          ),
        ),
      );
    }

    return ListView.separated(
      key: const ValueKey('viewers_list'),
      itemCount: viewers.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final v = viewers[idx];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: StoryDesignTokens.graphite,
            borderRadius:
                BorderRadius.circular(StoryDesignTokens.radiusControl),
            border: StoryDesignTokens.hairlineBorder(0.06),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: StoryDesignTokens.slate,
                backgroundImage: (v.avatarUrl?.isNotEmpty ?? false)
                    ? NetworkImage(v.avatarUrl!)
                    : null,
                child: (v.avatarUrl?.isNotEmpty ?? false)
                    ? null
                    : Text(
                        v.name.isNotEmpty ? v.name[0].toUpperCase() : '?',
                        style: StoryDesignTokens.uiStyle(
                          13,
                          color: StoryDesignTokens.inkPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StoryDesignTokens.uiStyle(
                        13.5,
                        weight: FontWeight.w600,
                      ),
                    ),
                    if (v.subtitle.isNotEmpty)
                      Text(
                        v.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StoryDesignTokens.uiStyle(
                          11.5,
                          color: StoryDesignTokens.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
              if (v.hasReplied)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Icon(
                    LucideIcons.messageCircle,
                    size: 14,
                    color: StoryDesignTokens.azureGlow,
                  ),
                ),
              if (v.reactionEmoji != null && v.reactionEmoji!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius:
                        BorderRadius.circular(StoryDesignTokens.radiusPill),
                  ),
                  child: Text(
                    v.reactionEmoji!,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildResponsesList(List<StoryWidgetResponse> responses) {
    if (responses.isEmpty) {
      return Center(
        key: const ValueKey('responses_empty'),
        child: Text(
          'No responses yet',
          style: StoryDesignTokens.uiStyle(
            13.5,
            color: StoryDesignTokens.inkMuted,
            weight: FontWeight.w500,
          ),
        ),
      );
    }

    return ListView.separated(
      key: const ValueKey('responses_list'),
      itemCount: responses.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final r = responses[idx];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: StoryDesignTokens.graphite,
            borderRadius: BorderRadius.circular(StoryDesignTokens.radiusCard),
            border: StoryDesignTokens.hairlineBorder(0.08),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      r.title,
                      style: StoryDesignTokens.uiStyle(
                        14,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (r.summary.isNotEmpty)
                    Text(
                      r.summary,
                      style: StoryDesignTokens.monoStyle(
                        11,
                        color: StoryDesignTokens.azureGlow,
                        weight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              if (r.entries.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (int i = 0; i < r.entries.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _ResponseEntryRow(entry: r.entries[i]),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _KpiTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _KpiTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: StoryDesignTokens.graphite,
          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
          border: StoryDesignTokens.hairlineBorder(0.08),
        ),
        child: Column(
          children: [
            Icon(icon, size: 15, color: StoryDesignTokens.azureGlow),
            const SizedBox(height: 5),
            Text(
              value,
              style: StoryDesignTokens.monoStyle(
                15,
                color: StoryDesignTokens.inkPrimary,
                weight: FontWeight.w700,
              ),
            ),
            Text(
              label,
              style: StoryDesignTokens.uiStyle(
                10.5,
                color: StoryDesignTokens.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResponseEntryRow extends StatelessWidget {
  final StoryResponseEntry entry;

  const _ResponseEntryRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final frac = entry.fraction?.clamp(0.0, 1.0);
    if (frac != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
        child: Container(
          height: 34,
          color: Colors.white.withValues(alpha: 0.06),
          child: Stack(
            fit: StackFit.expand,
            children: [
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: frac,
                child: ColoredBox(
                  color: StoryDesignTokens.azure.withValues(alpha: 0.42),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StoryDesignTokens.uiStyle(
                          12.5,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (entry.value.isNotEmpty)
                      Text(
                        entry.value,
                        style: StoryDesignTokens.monoStyle(
                          11.5,
                          color: StoryDesignTokens.inkPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusControl),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              entry.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: StoryDesignTokens.uiStyle(12.5, weight: FontWeight.w500),
            ),
          ),
          if (entry.value.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              entry.value,
              style: StoryDesignTokens.monoStyle(
                11,
                color: StoryDesignTokens.inkSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
