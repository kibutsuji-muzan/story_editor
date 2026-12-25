import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/editor_layer.dart';
import '../../core/models/media_source.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';

/// Display mode for [StoryViewerScreen] and [StoryPreviewScreen].
enum StoryViewMode {
  /// Default consumer view with reply bar and interactive voting/reactions.
  viewer,

  /// Author/owner view showing insights, viewer list, widget responses, and
  /// story management actions instead of the reply bar.
  owner,
}

/// Host-supplied viewer entry rendered inside the owner insights sheet.
class StoryViewerEntry {
  final String id;
  final String name;
  final String subtitle;
  final String? avatarUrl;
  final String? reactionEmoji;
  final bool hasReplied;

  const StoryViewerEntry({
    required this.id,
    required this.name,
    this.subtitle = '',
    this.avatarUrl,
    this.reactionEmoji,
    this.hasReplied = false,
  });
}

/// Individual choice or answer row inside a [StoryWidgetResponse].
class StoryResponseEntry {
  final String label;
  final String value;
  final double? fraction; // 0..1 optional bar fill for polls/sliders

  const StoryResponseEntry({
    required this.label,
    this.value = '',
    this.fraction,
  });
}

/// Aggregated response breakdown for a single interactive widget.
class StoryWidgetResponse {
  final String layerId;
  final String widgetType;
  final String title;
  final String summary;
  final List<StoryResponseEntry> entries;

  const StoryWidgetResponse({
    required this.layerId,
    required this.widgetType,
    required this.title,
    this.summary = '',
    this.entries = const [],
  });
}

/// Backend-agnostic insights bundle supplied by the host app for owner mode.
class StoryOwnerInsights {
  final int viewCount;
  final int reactionCount;
  final int replyCount;
  final List<StoryViewerEntry> viewers;
  final List<StoryWidgetResponse> widgetResponses;

  const StoryOwnerInsights({
    this.viewCount = 0,
    this.reactionCount = 0,
    this.replyCount = 0,
    this.viewers = const [],
    this.widgetResponses = const [],
  });
}

/// Host-supplied story segment (zero backend coupling in SDK).
class StorySegmentItem {
  final String id;
  final String? mediaUrl;
  final String title;
  final Duration duration;
  final List<Color> placeholderGradient;
  final bool isVideo;
  /// Optional compiled editor background + layers rendered interactively in
  /// [StoryViewerScreen].
  final MediaSource? background;
  final List<EditorLayer>? layers;
  final String? filterId;
  final String? effectId;

  const StorySegmentItem({
    required this.id,
    this.mediaUrl,
    this.title = '',
    this.duration = const Duration(seconds: 6),
    this.placeholderGradient = const [Color(0xFF8A4B3D), Color(0xFF1C2541)],
    this.isVideo = false,
    this.background,
    this.layers,
    this.filterId,
    this.effectId,
  });
}

/// Host-supplied story feed entry (no 24h expiry or social backend hardcoded).
class StoryFeedItem {
  final String id;
  final String authorName;
  final String subtitle;
  final String? avatarUrl;
  final bool isSeen;
  final bool isCurrentUser;
  final List<StorySegmentItem> segments;

  const StoryFeedItem({
    required this.id,
    required this.authorName,
    this.subtitle = '',
    this.avatarUrl,
    this.isSeen = false,
    this.isCurrentUser = false,
    this.segments = const [],
  });
}

/// Backend-agnostic Stories Home feed matching Penpot board `B1`.
class StoriesHomeScreen extends StatelessWidget {
  final List<StoryFeedItem> stories;
  final VoidCallback onCreateStory;
  final ValueChanged<StoryFeedItem> onOpenStory;
  final VoidCallback? onOpenSettings;
  final String title;

  const StoriesHomeScreen({
    super.key,
    required this.stories,
    required this.onCreateStory,
    required this.onOpenStory,
    this.onOpenSettings,
    this.title = 'Stories',
  });

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: StoryDesignTokens.obsidian,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  Text(
                    title,
                    style: StoryDesignTokens.uiStyle(
                      28,
                      weight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const Spacer(),
                  GlassCircleButton(
                    icon: LucideIcons.plus,
                    tooltip: 'Create Story',
                    iconColor: StoryDesignTokens.inkPrimary,
                    backgroundColor: StoryDesignTokens.azure,
                    borderColor: StoryDesignTokens.azure,
                    onPressed: onCreateStory,
                  ),
                  if (onOpenSettings != null) ...[
                    const SizedBox(width: 8),
                    GlassCircleButton(
                      icon: LucideIcons.settings,
                      tooltip: 'Settings',
                      onPressed: onOpenSettings,
                    ),
                  ],
                ],
              ),
            ),

            // Avatar ring strip (Your Story + host-supplied authors)
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: stories.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, idx) {
                  if (idx == 0) {
                    return _StoryAvatarTile(
                      label: 'Your Story',
                      isYour: true,
                      isSeen: true,
                      onTap: onCreateStory,
                    );
                  }
                  final item = stories[idx - 1];
                  return _StoryAvatarTile(
                    label: item.authorName,
                    isSeen: item.isSeen,
                    onTap: () => onOpenStory(item),
                  );
                },
              ),
            ),
            Divider(
              height: 20,
              indent: 20,
              endIndent: 20,
              color: Colors.white.withValues(alpha: 0.08),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Text(
                'Recent Stories',
                style: StoryDesignTokens.uiStyle(15, weight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 10),

            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.75,
                ),
                itemCount: stories.length,
                itemBuilder: (_, idx) {
                  final item = stories[idx];
                  final grad = item.segments.isNotEmpty
                      ? item.segments.first.placeholderGradient
                      : const [Color(0xFF1E293B), Color(0xFF0F172A)];
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onOpenStory(item);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: grad,
                        ),
                        border: Border.all(
                          color: item.isSeen
                              ? Colors.white.withValues(alpha: 0.09)
                              : StoryDesignTokens.azure.withValues(alpha: 0.72),
                          width: item.isSeen ? 1 : 1.8,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: StoryDesignTokens.obsidian.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: item.isSeen
                                        ? StoryDesignTokens.inkMuted
                                        : StoryDesignTokens.azureGlow,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  item.isSeen ? 'SEEN' : 'NEW',
                                  style: StoryDesignTokens.monoStyle(
                                    9,
                                    color: item.isSeen
                                        ? StoryDesignTokens.inkSecondary
                                        : StoryDesignTokens.azureGlow,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Text(
                            item.segments.isNotEmpty
                                ? item.segments.first.title
                                : item.authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StoryDesignTokens.uiStyle(15, weight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.subtitle.isNotEmpty ? item.subtitle : item.authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StoryDesignTokens.monoStyle(
                              10,
                              color: StoryDesignTokens.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, padding.bottom > 0 ? 8 : 16),
              child: GlassPillButton(
                label: 'Create Story',
                icon: LucideIcons.camera,
                primary: true,
                height: 50,
                fontSize: 14.5,
                onPressed: onCreateStory,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryAvatarTile extends StatelessWidget {
  final String label;
  final bool isSeen;
  final bool isYour;
  final VoidCallback onTap;

  const _StoryAvatarTile({
    required this.label,
    required this.isSeen,
    required this.onTap,
    this.isYour = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 66,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSeen || isYour
                          ? const Color(0xFF3F3F46)
                          : StoryDesignTokens.azure,
                      width: isSeen ? 1.8 : 2.4,
                    ),
                  ),
                  child: const CircleAvatar(
                    backgroundColor: StoryDesignTokens.graphite,
                    child: Icon(LucideIcons.user,
                        color: StoryDesignTokens.inkSecondary, size: 22),
                  ),
                ),
                if (isYour)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: StoryDesignTokens.azure,
                        shape: BoxShape.circle,
                        border: Border.all(color: StoryDesignTokens.obsidian, width: 2),
                      ),
                      child: const Icon(LucideIcons.plus,
                          size: 11, color: StoryDesignTokens.inkPrimary),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StoryDesignTokens.uiStyle(
                10.5,
                color: isSeen
                    ? StoryDesignTokens.inkMuted
                    : StoryDesignTokens.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
