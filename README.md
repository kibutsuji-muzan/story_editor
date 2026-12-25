<div align="center">

![Story Editor SDK banner](.github/assets/banner.png)

# Story Editor

Composable story capture, editing, timeline, and interactive playback for Flutter.

No bundled backend, no hardcoded API keys, and every surface can be replaced or extended from your app.

</div>

## Demo

<p align="center">
  <img src=".github/assets/demo.gif" alt="Live recording on Android: voting on a Poll, switching to Owner mode, and opening Activity Insights" width="290" />
</p>

<p align="center">
  <a href=".github/assets/demo.mp4">Watch MP4 (95 KB)</a> ·
  <a href=".github/assets/screen_editor.png">Editor</a> ·
  <a href=".github/assets/screen_widgets.png">Widgets</a> ·
  <a href=".github/assets/screen_timeline.png">Timeline</a> ·
  <a href=".github/assets/screen_story_view.png">Story View</a>
</p>

![Editing, widgets, poll composer, and addons screens](.github/assets/showcase_editor.png)

![Timeline editor, interactive viewer, owner mode, and activity insights screens](.github/assets/showcase_flow.png)

## Install

Add the package from Git in your `pubspec.yaml` (`publish_to: none` while in `0.0.1`):

```yaml
dependencies:
  story_editor:
    git:
      url: https://github.com/kibutsuji-muzan/story_editor.git
      ref: main
```

Then fetch dependencies:

```bash
flutter pub get
```

> [!NOTE]
> The core SDK avoids heavy native camera, gallery, GPS, and FFmpeg dependencies. Wire your own implementations using the interfaces in `example/lib/services/` as a reference.

## Quickstart

```dart
import 'package:flutter/material.dart';
import 'package:story_editor/story_editor.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final _controller = StoryEditorController();
  late final _registry = PluginRegistry.builtIn();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData.dark().copyWith(
        extensions: const [
          StoryThemeData(primaryAccent: Color(0xFF0A84FF)),
        ],
      ),
      home: StoryEditor(
        controller: _controller,
        pluginRegistry: _registry,
        config: StoryEditorConfig(
          mediaApiKeys: MediaApiKeys(
            klipyApiKey: const String.fromEnvironment('KLIPY_API_KEY'),
            giphyApiKey: const String.fromEnvironment('GIPHY_API_KEY'),
          ),
          exporter: CompositedStoryExporter(
            videoEncoder: (plan, onProgress) async {
              // Hand plan.planPath and plan.projectJsonPath to FFmpeg or a native encoder.
              return StoryExportResult.ok(outputPath: plan.planPath);
            },
          ),
        ),
      ),
    );
  }
}
```

## What you can do

- **Editor canvas:** Text with fonts, colors, backgrounds, and hero transitions; drawing; stickers and GIFs; swipeable filters and effects; safe zones; undo/redo; layers manager; drag-to-trash deletion.
- **Interactive widgets:** Poll (2 to 6 options with live percentages and one-shot vote lock), Question, Emoji Slider, Countdown, Link, Location, Date/Time, Photo stack, and Reaction (repeatable emoji burst).
- **Timeline editor:** Gap-free video spine, non-overlapping element rows that collapse to thin lines when unselected, trim, split, reorder, speed, zoom, and Poll insertion.
- **Story View:** Viewer mode with interactive widgets and Owner mode with an Activity Insights sheet (views, reactions, replies, responses).
- **Plugin system:** Register multiple `LayerType.custom` plugins without collisions via string-keyed lookup in `PluginRegistry`. Supply interactive Story View UI, settings sheets inside `LayersManagerSheet`, timeline labels, and JSON serialization.
- **Addons and tools:** `AddonManager` enforces declared `editorRead`, `editorWrite`, `cameraControl`, and `uiRegister` permissions at runtime and isolates thrown errors. Registered `EditorTool` items appear in the Widgets sheet automatically, and `AddonsSheet` appears in the expanded rail when at least one addon is registered.
- **Scoped configuration:** `StoryEditorConfigScope` isolates sibling editors. `StoryThemeData` overrides accents, surfaces, radii, and blur through Flutter `ThemeExtension`. `StoryEditorBuilders` overrides the rail, bottom action, widgets sheet, layer wrapper, timeline, export sheet, owner insights, loading view, and error view.
- **Export:** `CompositedStoryExporter` writes composited PNG snapshots via `RepaintBoundary`, editable `.story.json` project files, and `.composition.json` plans for video encoders.

## Custom plugins

Extend `EditorPlugin` with `InteractiveStoryPluginMixin` and `PluginMetadataMixin` to add a new widget across the canvas, Story View, layers sheet, timeline, and JSON export without touching package source:

```dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:story_editor/story_editor.dart';

class BadgePlugin extends EditorPlugin
    with InteractiveStoryPluginMixin, PluginMetadataMixin {
  const BadgePlugin()
      : super(id: 'badge', name: 'Badge', icon: LucideIcons.badgeCheck);

  @override
  String get layerTypeKey => 'custom_badge';

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.custom};

  @override
  Set<String> get supportedWidgetTypes => const {'custom_badge'};

  @override
  EditorLayer createLayer() => CustomStoryLayer(
        id: LayerUtils.generateUniqueId('badge'),
        customType: 'custom_badge',
        element: const StoryElement(id: 'badge', type: 'custom_badge'),
      );

  @override
  String timelineLabel(EditorLayer layer) => 'Badge';

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) =>
      const Text('Badge');

  @override
  Widget? buildInteractiveLayer(
    BuildContext context,
    EditorLayer layer,
    StoryInteractionContext interaction,
  ) {
    return ElevatedButton(
      onPressed: () {
        interaction.emit(layer.id, 'custom_badge', {'tapped': true});
        interaction.burstEmoji('✨');
      },
      child: const Text('Tap badge'),
    );
  }

  @override
  Widget? buildSettingsSheet(BuildContext context, EditorLayer layer) =>
      const SizedBox(height: 120, child: Center(child: Text('Badge settings')));

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => layer.toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) =>
      CustomStoryLayer.fromJson(json);
}
```

Register it in a scoped `PluginRegistry`:

```dart
final registry = PluginRegistry.builtIn()..register(const BadgePlugin());
```

## Configuration

| Field | Purpose |
| --- | --- |
| `mediaApiKeys` | Pass your own `klipyApiKey`, `giphyApiKey`, base URL proxies, or `customKeys` map. |
| `widgetDisplayStyle` | `WidgetDisplayStyle.preview` (live previews) or `WidgetDisplayStyle.labelWithIcon` (compact pills). |
| `builders` | Override `railBuilder`, `bottomActionBuilder`, `widgetsSheetBuilder`, `timelineBuilder`, `exportSheetBuilder`, `ownerInsightsBuilder`, `layerWrapperBuilder`, `loadingBuilder`, or `errorBuilder`. |
| `exporter` | Plug in `CompositedStoryExporter` or your own `StoryExporter`. |
| `StoryThemeData` | Register in `ThemeData.extensions` to override accent, surface, sheet, ink, radius, and blur tokens. |

## Notes

- **API keys:** No KLIPY or GIPHY keys ship in the package. Pass them via `MediaApiKeys` or `--dart-define=KLIPY_API_KEY=...`. When no KLIPY key is set and `enableKeylessStickerFallback` is `true`, `IconifyStickerProvider` handles keyless sticker search.
- **Native integrations:** The SDK includes `CameraService`, `GalleryService`, `PermissionService`, and `LocationPlugin.currentLocationFetcher` contracts plus `SimulatedCameraService`. Working device adapters live in `example/lib/services/`.
- **Video export:** `CompositedStoryExporter` handles composited PNG and editable `.story.json` locally. MP4 and MOV encoding with burned-in layers requires a host `videoEncoder` callback (for example, FFmpeg or a platform encoder); otherwise it writes `.composition.json` and returns a failure naming that path.
- **Test suite:** Run `flutter analyze --no-fatal-infos lib/ test/plugin_extensibility_test.dart`, `flutter test`, and `(cd example && flutter analyze && flutter test)`.

## License

MIT. See [LICENSE](LICENSE).
