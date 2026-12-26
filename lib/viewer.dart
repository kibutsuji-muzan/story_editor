/// Viewer entry point for `storia_sdk`.
///
/// Import `package:storia_sdk/viewer.dart` to map the consumer Story Feed,
/// compiled interactive Story Viewer, and preview screens without pulling in
/// editor-only chrome or timeline UI.
library;

export 'src/core/models/editor_extensions.dart' show StoryThemeData;
export 'src/core/models/editor_layer.dart';
export 'src/core/models/media_source.dart';
export 'src/core/models/transform_data.dart';
export 'src/plugins/editor_plugin.dart';
export 'src/plugins/plugin_registry.dart';
export 'src/features/filters/filter_pipeline.dart';
export 'src/features/effects/effects_engine.dart';
export 'src/ui/stories/stories_home_screen.dart'
    show StoryFeedItem, StorySegmentItem, StoriesHomeScreen, StoryViewMode;
export 'src/ui/stories/story_viewer_screen.dart';
export 'src/ui/stories/interactive_story_layer.dart';
export 'src/ui/stories/emoji_burst_overlay.dart';
export 'src/ui/preview/story_preview_screen.dart';
export 'src/themes/story_design_tokens.dart';
export 'src/widgets/story_sticker_surface.dart';
