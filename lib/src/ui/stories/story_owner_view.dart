import 'package:flutter/material.dart';

import '../../plugins/plugin_registry.dart';
import 'stories_home_screen.dart';
import 'story_viewer_screen.dart';

/// Dedicated author/poster view component for a published story.
///
/// Renders the story in [StoryViewMode.owner] with the compact viewer-count
/// dock, swipe-up Activity Insights sheet, and host-supplied Add / Save / Share
/// / Delete callbacks.
class StoryOwnerView extends StatelessWidget {
  final StoryFeedItem story;
  final StoryOwnerInsights? insights;
  final VoidCallback? onComplete;
  final VoidCallback? onAddMore;
  final VoidCallback? onSaveSegment;
  final VoidCallback? onShareSegment;
  final VoidCallback? onDeleteSegment;
  final PluginRegistry? pluginRegistry;

  const StoryOwnerView({
    super.key,
    required this.story,
    this.insights,
    this.onComplete,
    this.onAddMore,
    this.onSaveSegment,
    this.onShareSegment,
    this.onDeleteSegment,
    this.pluginRegistry,
  });

  @override
  Widget build(BuildContext context) {
    return StoryViewerScreen(
      story: story,
      mode: StoryViewMode.owner,
      insights: insights,
      onComplete: onComplete,
      onAddMore: onAddMore,
      onSaveSegment: onSaveSegment,
      onShareSegment: onShareSegment,
      onDeleteSegment: onDeleteSegment,
      pluginRegistry: pluginRegistry,
      showReplyBar: false,
    );
  }
}
