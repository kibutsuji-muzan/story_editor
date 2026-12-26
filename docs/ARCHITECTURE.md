# Architecture Guide (Plain English)

`storia_sdk` is built around one simple rule: **the SDK handles story UI and editing math; your app handles the camera, permissions, and backend.**

If you are opening this repo for the first time, you can understand the whole package in five minutes below.

## The 3-Screen Mental Model

Instead of forcing one giant widget onto your app, `storia_sdk` splits the user journey into three independent imports you can map directly to your routes:

```mermaid
flowchart LR
  App["Your App<br/>(Camera, Permissions, Backend)"]
  Editor["editor.dart<br/>StoryEditor"]
  Viewer["viewer.dart<br/>StoryViewerScreen"]
  Owner["owner.dart<br/>StoryOwnerView"]

  App -->|"1. Pass photo/video"| Editor
  Editor -->|"2. Save JSON / PNG"| App
  App -->|"3. Fetch StoryFeedItem"| Viewer
  Viewer -->|"4. Send taps/votes/replies"| App
  App -->|"5. Send StoryOwnerInsights"| Owner
```

| Import | Main widgets | When to use it |
| --- | --- | --- |
| `package:storia_sdk/editor.dart` | `StoryEditor`, `StoryCanvas`, `VideoTimelineScreen`, `CompositedStoryExporter` | Creating or editing a story (text, draw, stickers, widgets, filters, timeline). |
| `package:storia_sdk/viewer.dart` | `StoryViewerScreen`, `StoriesHomeScreen`, `InteractiveStoryLayer`, `StoryPreviewScreen` | Showing stories to other users so they can tap polls, slide emojis, answer questions, and reply. |
| `package:storia_sdk/owner.dart` | `StoryOwnerView`, `StoryOwnerDock`, `StoryOwnerInsightsSheet` | Showing the person who posted the story who viewed it, their reactions, and poll/slider results. |
| `package:storia_sdk/storia_sdk.dart` | Everything above | Convenient when you just want one single import. |

## What lives inside `lib/src/`?

Here is a plain-English map of the folders so you know where to look:

```text
lib/
├── editor.dart                 # Public entry point: Editor
├── viewer.dart                 # Public entry point: Viewer
├── owner.dart                  # Public entry point: Owner View
├── storia_sdk.dart             # Full barrel export
├── extensions/                 # Small helpers on Color, BuildContext, Matrix4
└── src/
    ├── core/
    │   ├── models/             # Config, StoryEditorBuilders, StoryThemeData, layers, transforms
    │   ├── controllers/        # StoryEditorController (single source of truth for editor state)
    │   ├── services/           # JSON serialization, gestures, dismissible overlays
    │   └── utils/              # ID generation, matrix math, trash-can snap metrics
    ├── editor/                 # StoryEditor, StoryCanvas (gestures & live look wipe), EditorToolbar
    ├── features/               # Built-in widgets & tools (text, drawing, sticker, image, polls,
    │                           #   question, emoji_slider, countdown, link, location, datetime,
    │                           #   reaction, filters, effects, music, timer)
    ├── layers/                 # LayerFrame (drag/pinch/rotate with no jitter), renderers
    ├── timeline/               # Pure TimelineEngine (split, trim, reorder, speed, undo/redo)
    ├── plugins/                # EditorPlugin base, mixins, and O(1) PluginRegistry
    ├── addons/                 # AddonManager with runtime permission checks + example addons
    ├── tools/                  # ToolRegistry (renders pills automatically in Widgets sheet)
    ├── media/                  # MediaApiKeys, KLIPY/GIPHY/Iconify/Audius providers, recent store
    ├── export/                 # CompositedStoryExporter (PNG + JSON + video plan)
    ├── document/               # StoryDocument & DraftManager
    ├── history/                # Command-based undo/redo
    ├── events/                 # EventBus
    ├── themes/                 # StoryDesignTokens (Inter default, dark-room palette)
    ├── widgets/                # Shared rounded surfaces, buttons, cards, TrashCan
    └── ui/
        ├── sheets/             # Widgets/GIFs/Stickers sheet, Layers, Filters & Effects, Addons
        ├── stories/            # StoriesHomeScreen, StoryViewerScreen, StoryOwnerView, insights
        ├── timeline/           # VideoTimelineScreen
        ├── preview/            # StoryPreviewScreen (Viewer | Owner toggle + export)
        ├── export/             # ExportSettingsSheet
        ├── slots/              # UISlotView extension slots
        └── states/             # StoryLoadingView, StoryEmptyView, StoryErrorView
```

## Why Camera and Permissions Are NOT in `storia_sdk`

Early versions bundled camera capture and `permission_handler`. They were removed on purpose:

1. **Smaller, simpler installs:** Apps that already have a camera, picker, or permission flow do not get duplicate native plugins or iOS/Android manifest conflicts.
2. **Works everywhere:** `storia_sdk` does not pull in `permission_handler` or camera platform channels.
3. **Full control:** You decide when to ask for camera, gallery, or GPS permissions and pass the resulting file/bytes/URL into `StoryEditorController.setBackground(...)`.

See `example/lib/services/` for working reference adapters (`image_picker_gallery_service.dart` and `geolocator_location_fetcher.dart`).

## How Layers Work (The Secret to Custom Plugins)

Every item placed on the canvas (text, sticker, poll, emoji slider, or your own custom widget) is an **`EditorLayer`** with:

- a unique `id`
- a `TransformData` (4x4 `Matrix4` storing position, scale, and rotation)
- a `toJson()` method and a matching plugin `fromJson()` factory

`PluginRegistry` keeps O(1) hash maps by:
1. plugin `id`
2. custom string key (`layerTypeKey`, case-insensitive) — **this lets dozens of third-party plugins share `LayerType.custom` without colliding**
3. built-in `LayerType`
4. JSON `widget` key

So saving a story on one device and restoring it on another device is just:

```dart
final jsonList = controller.layers.map((l) => registry.toJson(l)).toList();
// ...send over HTTP, WebSocket, Firebase, or save locally...
final restored = jsonList.map((j) => registry.fromJson(j)).whereType<EditorLayer>().toList();
```

## How Export Works

`CompositedStoryExporter` avoids shipping FFmpeg inside the SDK:

- **Editable project (`.story.json`):** always works locally with zero platform dependencies.
- **Composited PNG:** renders the exact `RepaintBoundary` (`captureKey`) including text, stickers, drawings, filters, and effects.
- **MP4 / MOV video:** writes `.story.json` + `.composition.json` (`ExportCompositionPlan`) and calls your optional `videoEncoder` callback (for example FFmpeg or a native encoder). If you do not supply `videoEncoder`, it returns an explicit failure pointing to the saved `.composition.json` plan rather than silently copying an unedited background video.

## Multi-Instance Safety

- `StoryEditorConfigScope` (an `InheritedWidget`) scopes `StoryEditorConfig` to a specific `StoryEditor` subtree so two editors can have different configs/builders/exporters side by side.
- `PluginRegistry` can be passed explicitly to `StoryEditor`, `StoryPreviewScreen`, `StoryViewerScreen`, `StoryOwnerView`, `VideoTimelineScreen`, `LayersManagerSheet`, `TextEditorSheet`, `TimelineEngine.fromEditor`, and `StoryEditorController.loadDocument`.
- `StoryThemeData` is a standard Flutter `ThemeExtension`, so you override colors, radii, and blur in `ThemeData.extensions`.

> Note: A few registries (`EventBus.global`, `FilterPipeline.instance`, `EffectsEngine.instance`, `StickerRegistry.instance`, `RecentMediaStore.instance`, `MediaProviderRegistry.instance`, `AddonManager.instance`) are still shared singletons inside the process.
