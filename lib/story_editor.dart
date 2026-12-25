// Core Models & Documents
export 'src/core/models/config.dart';
export 'src/core/models/editor_extensions.dart';
export 'src/core/models/editor_layer.dart';
export 'src/core/models/transform_data.dart';
export 'src/core/models/editor_state.dart';
export 'src/core/models/media_source.dart';
export 'src/document/story_document.dart';
export 'src/document/draft_manager.dart';

// Elements & Custom Layers
export 'src/elements/story_element.dart';
export 'src/elements/element_registry.dart';
export 'src/elements/custom_story_plugin.dart';
export 'src/features/text/text_layer.dart';
export 'src/features/image/image_layer.dart';
export 'src/features/sticker/sticker_layer.dart';
export 'src/features/timer/timer_layer.dart';
export 'src/features/polls/polls_layer.dart';
export 'src/features/music/music_layer.dart';
export 'src/features/drawing/drawing_engine.dart';
export 'src/features/drawing/drawing_plugin.dart';
export 'src/features/drawing/drawing_canvas_overlay.dart';
export 'src/features/location/location_layer.dart';
export 'src/features/location/location_plugin.dart';
export 'src/features/link/link_layer.dart';
export 'src/features/link/link_plugin.dart';
export 'src/features/datetime/datetime_layer.dart';
export 'src/features/datetime/datetime_plugin.dart';
export 'src/features/question/question_layer.dart';
export 'src/features/question/question_plugin.dart';
export 'src/features/emoji_slider/emoji_slider_layer.dart';
export 'src/features/emoji_slider/emoji_slider_plugin.dart';
export 'src/features/countdown/countdown_layer.dart';
export 'src/features/countdown/countdown_plugin.dart';
export 'src/features/reaction/reaction_layer.dart';
export 'src/features/reaction/reaction_plugin.dart';
export 'src/widgets/story_sticker_surface.dart';

// Camera System
export 'src/camera/camera_service.dart';
export 'src/camera/simulated_camera_service.dart';
export 'src/camera/camera_controller.dart';
export 'src/ui/camera/snapchat_camera_view.dart';

// Media & Permissions
export 'src/media/media_asset.dart';
export 'src/media/gallery_service.dart';
export 'src/permissions/permission_service.dart';

// Events
export 'src/events/event_bus.dart';

// History & Commands
export 'src/history/editor_command.dart';
export 'src/history/history_manager.dart';

// Core Controllers
export 'src/core/controllers/story_editor_controller.dart';
export 'src/core/controllers/history_controller.dart';
export 'src/core/controllers/selection_controller.dart';
export 'src/core/controllers/trash_can_controller.dart';

// Filters & Effects Engine
export 'src/features/filters/filter_pipeline.dart';
export 'src/features/effects/effects_engine.dart';

// Tools & UI Slots
export 'src/tools/tool_registry.dart';
export 'src/ui/slots/ui_slot_system.dart';

// Addon & Plugin Platform
export 'src/addons/addon_api.dart';
export 'src/addons/addon_manager.dart';
export 'src/addons/examples/confetti_addon.dart';
export 'src/addons/examples/ai_magic_addon.dart';
export 'src/plugins/editor_plugin.dart';
export 'src/plugins/plugin_registry.dart';
export 'src/features/image/image_plugin.dart';
export 'src/features/music/music_plugin.dart';
export 'src/features/music/music_manager.dart';
export 'src/features/video/video_editor_controls.dart';
export 'src/features/polls/polls_plugin.dart';
export 'src/features/sticker/sticker_plugin.dart';
export 'src/features/sticker/sticker_registry.dart';
export 'src/features/text/text_plugin.dart';
export 'src/features/text/font_registry.dart';
export 'src/features/timer/timer_plugin.dart';

// Templates
export 'src/templates/template_registry.dart';

// Safe Zones, Overlays, Sheets, Stories, Timeline, Export, States & Preview
export 'src/ui/safe_zones_overlay.dart';
export 'src/ui/preview/story_preview_screen.dart';
export 'src/ui/sheets/filters_effects_sheet.dart';
export 'src/ui/sheets/assets_browser_sheet.dart';
export 'src/ui/sheets/addons_sheet.dart';
export 'src/ui/sheets/layers_manager_sheet.dart';
export 'src/ui/stories/emoji_burst_overlay.dart';
export 'src/ui/stories/interactive_story_layer.dart';
export 'src/ui/stories/owner_insights_sheet.dart';
export 'src/ui/stories/stories_home_screen.dart';
export 'src/ui/stories/story_viewer_screen.dart';
export 'src/timeline/timeline_engine.dart';
export 'src/ui/timeline/video_timeline_screen.dart';
export 'src/ui/export/export_settings_sheet.dart';
export 'src/ui/states/editor_state_views.dart';
export 'src/media/media_providers.dart';
export 'src/media/media_api_keys.dart';
export 'src/media/free_media_providers.dart';
export 'src/media/recent_media_store.dart';

// Core Services
export 'src/core/services/serialization_service.dart';
export 'src/core/services/export_service.dart';
export 'src/core/services/gesture_service.dart';

// Constants & Utilities
export 'src/core/constants/editor_defaults.dart';
export 'src/core/constants/editor_limits.dart';
export 'src/core/utils/matrix_utils.dart';
export 'src/core/utils/export_utils.dart';
export 'src/core/utils/layer_utils.dart';
export 'src/core/utils/layer_frame_metrics.dart';
export 'src/core/utils/trash_can_metrics.dart';

// Main Editor Viewport & Widgets
export 'src/editor/story_editor.dart';
export 'src/editor/story_canvas.dart';
export 'src/editor/editor_toolbar.dart';
export 'src/editor/editor_overlay.dart';
export 'src/layers/widgets/layer_frame.dart';

// Renderers & Interactions
export 'src/layers/renderers/layer_renderer.dart';
export 'src/layers/renderers/text_renderer.dart';
export 'src/layers/renderers/image_renderer.dart';
export 'src/layers/interactions/draggable_layer.dart';
export 'src/layers/interactions/scalable_layer.dart';
export 'src/layers/interactions/rotatable_layer.dart';

// Animations Engine
export 'src/animations/animation_engine.dart';
export 'src/animations/animation_models.dart';
export 'src/animations/presets/fade_animation.dart';
export 'src/animations/presets/slide_animation.dart';
export 'src/animations/presets/scale_animation.dart';

// Exporters & Pipeline
export 'src/export/composited_story_exporter.dart';
export 'src/export/image_exporter.dart';
export 'src/export/video_exporter.dart';
export 'src/export/render_pipeline.dart';

// Themes & HUD Primitives
export 'src/themes/story_design_tokens.dart';
export 'src/themes/editor_theme.dart';
export 'src/themes/toolbar_theme.dart';
export 'src/themes/canvas_theme.dart';
export 'src/widgets/hud_primitives.dart';

// Extensions
export 'extensions/color_extensions.dart';
export 'extensions/context_extensions.dart';
