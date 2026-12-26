<div align="center">

![Storia SDK banner](.github/assets/banner.png)

# Storia SDK

Composable story editor, timeline, interactive viewer, and owner insights for Flutter.

No camera lock-in, no permission plugin bloat, no hardcoded backend, and no bundled API keys.

</div>

## Live two-device demo

Recorded directly on two physical Android devices talking over a tiny local USB relay (`example/`): **Phone (Owner)** posts a live story with a Poll, Emoji Slider, and Reaction; **Tablet (Viewer)** receives it, votes, drags the slider, and taps the reaction; **Phone (Owner)** receives the view count, reactions, and widget responses live.

<p align="center">
  <img src=".github/assets/dual_demo.gif" alt="Side-by-side live demo: Phone posts a story as Owner while Tablet votes and reacts as Viewer" width="560" />
</p>

<p align="center">
  <a href=".github/assets/dual_owner_viewer.mp4">Side-by-side MP4 (312 KB)</a> ·
  <a href=".github/assets/owner_demo.mp4">Owner phone MP4 (91 KB)</a> ·
  <a href=".github/assets/viewer_demo.mp4">Viewer tablet MP4 (67 KB)</a> ·
  <a href=".github/assets/demo.mp4">Single-device Poll & Insights MP4 (95 KB)</a>
</p>

![Editing, widgets, poll composer, and addons screens](.github/assets/showcase_editor.png)

![Timeline editor, interactive viewer, owner mode, and activity insights screens](.github/assets/showcase_flow.png)

## How it works (for newcomers)

Think of `storia_sdk` as **three separate LEGO pieces** you plug into your own app routes:

```mermaid
flowchart LR
  Host["Your App<br/>(Camera, Permissions, Backend)"]
  Ed["editor.dart<br/>StoryEditor"]
  Vw["viewer.dart<br/>StoryViewerScreen"]
  Ow["owner.dart<br/>StoryOwnerView"]

  Host -->|"Photo / video / gradient"| Ed
  Ed -->|"Serialized layers JSON / PNG"| Host
  Host -->|"StoryFeedItem"| Vw
  Vw -->|"Views, votes, replies"| Host
  Host -->|"StoryOwnerInsights"| Ow
```

| Entry point | Main widget(s) | What it does |
| --- | --- | --- |
| `package:storia_sdk/editor.dart` | `StoryEditor`, `StoryCanvas`, `VideoTimelineScreen`, `CompositedStoryExporter` | Lets users create and edit stories (text, draw, stickers, widgets, filters, timeline). |
| `package:storia_sdk/viewer.dart` | `StoryViewerScreen`, `StoriesHomeScreen`, `InteractiveStoryLayer`, `StoryPreviewScreen` | Plays stories to viewers with interactive polls, questions, sliders, reactions, and replies. |
| `package:storia_sdk/owner.dart` | `StoryOwnerView`, `StoryOwnerDock`, `StoryOwnerInsightsSheet` | Shows the story author who viewed it, reactions, replies, and widget response bars. |
| `package:storia_sdk/storia_sdk.dart` | All of the above | Single barrel import when you want everything in one line. |

**Why camera and permissions are NOT included:** `storia_sdk` deliberately excludes camera plugins and `permission_handler` so it never conflicts with your app's camera, gallery picker, or OS permission prompts. Capture or pick media in your app and pass it to `controller.setBackground(...)`.

## Install

Add `storia_sdk` from Git in your `pubspec.yaml` (`publish_to: none` while in `0.0.1`):

```yaml
dependencies:
  storia_sdk:
    git:
      url: https://github.com/kibutsuji-muzan/storia_sdk.git
      ref: main
```

```bash
flutter pub get
```

## Quickstart

Map the three pieces directly to routes in your app:

```dart
import 'package:flutter/material.dart';
import 'package:storia_sdk/editor.dart' as editor;
import 'package:storia_sdk/owner.dart' as owner;
import 'package:storia_sdk/viewer.dart' as viewer;

// 1. Open the Editor (seed a background from your camera or gallery)
final controller = editor.StoryEditorController()
  ..setBackground(
    const editor.NetworkMediaSource(
      'gradient://FF111827,FF1D4ED8,FF0B0F1A',
      type: editor.MediaType.image,
    ),
  );

// 2. Editor screen
editor.StoryEditor(
  controller: controller,
  onTapSend: () {
    final registry = editor.PluginRegistry.builtIn();
    final jsonLayers = controller.layers.map(registry.toJson).toList();
    // Save jsonLayers + media URL to your backend
  },
  config: const editor.StoryEditorConfig(
    mediaApiKeys: editor.MediaApiKeys(
      klipyApiKey: String.fromEnvironment('KLIPY_API_KEY'),
      giphyApiKey: String.fromEnvironment('GIPHY_API_KEY'),
    ),
  ),
);

// 3. Viewer screen (for followers / other devices)
viewer.StoryViewerScreen(
  story: fetchedStory,
  onWidgetInteraction: (event) => sendToBackend(event),
  onReaction: () => sendReaction(),
  onReply: (message) => sendReply(message),
);

// 4. Owner view (for the user who posted the story)
owner.StoryOwnerView(
  story: myPostedStory,
  insights: aggregatedInsights,
  onAddMore: () => openEditor(),
  onDeleteSegment: () => deleteFromBackend(),
);
```

## What data your app handles

Because `storia_sdk` never locks you into a server, your app owns these 6 small data flows (full JSON examples are in [docs/DATA_CONTRACTS.md](docs/DATA_CONTRACTS.md)):

1. **Publish story:** Save story metadata, media URL (or gradient), `filterId`/`effectId`, and `layers[]` serialized via `PluginRegistry.toJson`.
2. **Load feed:** Convert saved rows into `StoryFeedItem` / `StorySegmentItem` and restore `layers` via `PluginRegistry.fromJson`.
3. **Track views:** Record `(storyId, viewerId, viewedAt)` when a viewer opens a segment; pass `isSeen` back to the feed.
4. **Interactive events:** Handle `onWidgetInteraction(StoryWidgetInteraction)` for `polls`, `question`, `emoji_slider`, `reaction`, `countdown`, plus `onLinkTap`, `onLocationTap`, and custom plugins.
5. **Reactions & replies:** Save heart reactions (`onReaction`) and DM replies (`onReply`).
6. **Owner insights:** Pass `StoryOwnerInsights(viewCount, reactionCount, replyCount, viewers, widgetResponses)` into `StoryOwnerView`.

> [!NOTE]
> The `example/` app includes a tiny local USB relay client (`example/lib/services/relay_client.dart`) only to demonstrate two physical devices talking over `adb reverse tcp:8787 tcp:8787`. Replace it with Firebase, Supabase, REST, or WebSockets in a real app.

## Deep-dive documentation

- **[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)** — Plain-English map of every folder, how layers serialize, and why camera/permissions stay outside the SDK.
- **[docs/DATA_CONTRACTS.md](docs/DATA_CONTRACTS.md)** — Exact JSON payloads captured from our live two-device run for every endpoint and interactive widget.
- **[docs/PLUGINS_AND_CUSTOMIZATION.md](docs/PLUGINS_AND_CUSTOMIZATION.md)** — Step-by-step guide to building custom plugins, theming with `StoryThemeData`, replacing UI via `StoryEditorBuilders`, passing `MediaApiKeys`, using `AddonManager` and `ToolRegistry`, and plugging in an FFmpeg `videoEncoder`.

## What you can do

- **Editor canvas:** Text with fonts, colors, backgrounds, and hero transitions; drawing; stickers and GIFs; swipeable filters and effects; safe zones; undo/redo; layers manager; drag-to-trash deletion.
- **Interactive widgets:** Poll (2 to 6 options with live `%` bars and one-shot vote lock), Question, Emoji Slider, Countdown, Link, Location, Date/Time, Photo stack, and Reaction (repeatable emoji burst).
- **Timeline editor:** Gap-free video spine, non-overlapping element rows that collapse to thin lines when unselected, trim, split, reorder, speed, zoom, and Poll insertion.
- **Extensible plugins:** Multiple `LayerType.custom` plugins coexist without collisions via string-keyed lookup in `PluginRegistry`, each with its own canvas UI, interactive Story View UI, settings sheet, timeline label, and JSON serialization.
- **Custom themes & chrome:** `StoryThemeData` (`ThemeExtension`), `StoryEditorBuilders` (9 override slots), and `StoryEditorConfigScope` (for running sibling editors independently).
- **Addons & tools:** `AddonManager` isolates thrown errors and enforces declared permissions (`editorRead`, `editorWrite`, `uiRegister`) at runtime. Registered `EditorTool` items appear inside the Widgets sheet automatically.
- **Export:** `CompositedStoryExporter` writes composited PNG snapshots via `RepaintBoundary`, editable `.story.json` project files, and `.composition.json` plans for video encoders.

## Honest notes

- **API keys:** No KLIPY or GIPHY keys ship in the package. Pass them via `MediaApiKeys` or `--dart-define=KLIPY_API_KEY=...`. When no KLIPY key is set, keyless Iconify SVG stickers work out of the box.
- **Video export:** `CompositedStoryExporter` handles composited PNG and editable `.story.json` locally. MP4/MOV encoding with burned-in layers requires a host `videoEncoder` callback (such as FFmpeg or a native encoder); otherwise it saves `.composition.json` and returns a failure naming that path.
- **Test commands:** Run `flutter analyze --no-fatal-infos lib/ test/`, `flutter test`, and `(cd example && flutter analyze && flutter test)`.

## License

MIT. See [LICENSE](LICENSE).
