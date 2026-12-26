# Plugins, Themes, API Keys & Customization

You do not need to fork or edit `storia_sdk` source code to add new widgets, re-skin the editor, supply your own GIF/sticker API keys, or plug in a custom video exporter.

This guide covers every extension point with copy-pasteable code.

---

## 1. Build a Custom Widget Plugin

Extend `EditorPlugin` and mix in:

- `InteractiveStoryPluginMixin` to provide interactive UI in `StoryViewerScreen`
- `PluginMetadataMixin` to declare `version`, `description`, `minSdkVersion`, and `dependencies`

You can register **multiple custom plugins** that all share `LayerType.custom`. `PluginRegistry` indexes them by `layerTypeKey` (case-insensitive) so they never collide.

```dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:storia_sdk/storia_sdk.dart';

class CouponPlugin extends EditorPlugin
    with InteractiveStoryPluginMixin, PluginMetadataMixin {
  const CouponPlugin()
      : super(id: 'coupon', name: 'Coupon', icon: LucideIcons.ticket);

  @override
  String get version => '1.0.0';

  @override
  String get description => 'Tappable discount code sticker';

  @override
  String get layerTypeKey => 'promo_coupon';

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.custom};

  @override
  Set<String> get supportedWidgetTypes => const {'promo_coupon'};

  @override
  EditorLayer createLayer() => CustomStoryLayer(
        id: LayerUtils.generateUniqueId('coupon'),
        customType: 'promo_coupon',
        element: const StoryElement(
          id: 'coupon',
          type: 'promo_coupon',
          data: {'code': 'SAVE20'},
        ),
      );

  // Label shown on its Timeline track row
  @override
  String timelineLabel(EditorLayer layer) => 'Coupon';

  // Appearance inside the Editor canvas & Widgets sheet preview
  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    final custom = layer as CustomStoryLayer;
    final code = custom.element.data['code']?.toString() ?? 'CODE';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'Use $code',
        style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
      ),
    );
  }

  // Interactive behavior inside StoryViewerScreen
  @override
  Widget? buildInteractiveLayer(
    BuildContext context,
    EditorLayer layer,
    StoryInteractionContext interaction,
  ) {
    return GestureDetector(
      onTap: () {
        interaction.emit(layer.id, 'promo_coupon', {'claimed': true});
        interaction.burstEmoji('🎉');
      },
      child: buildLayer(context, layer),
    );
  }

  // Optional settings button shown for this layer inside LayersManagerSheet
  @override
  Widget? buildSettingsSheet(BuildContext context, EditorLayer layer) {
    return const SizedBox(
      height: 140,
      child: Center(child: Text('Coupon settings')),
    );
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => layer.toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) =>
      CustomStoryLayer.fromJson(json);
}
```

Pass the same scoped `PluginRegistry` into the Editor, Viewer, and Owner View:

```dart
final registry = PluginRegistry.builtIn()..register(const CouponPlugin());

StoryEditor(controller: controller, pluginRegistry: registry);
StoryViewerScreen(story: story, pluginRegistry: registry);
StoryOwnerView(story: story, pluginRegistry: registry);
```

---

## 2. Supply Your Own GIF & Sticker API Keys

No API keys are bundled in `storia_sdk`. Pass your own at runtime or with `--dart-define`:

```dart
final config = StoryEditorConfig(
  mediaApiKeys: MediaApiKeys(
    klipyApiKey: const String.fromEnvironment('KLIPY_API_KEY'),
    giphyApiKey: const String.fromEnvironment('GIPHY_API_KEY'),
    // Optional proxy URL overrides:
    // klipyBaseUrl: 'https://your-proxy.example.com/klipy',
    // giphyBaseUrl: 'https://your-proxy.example.com/giphy',
    // Optional extra keys for your own media plugins:
    customKeys: const {'my_music_provider': 'your-key'},
    // Keyless Iconify SVG stickers work out of the box when no KLIPY key is set:
    enableKeylessStickerFallback: true,
  ),
);
```

Run your app with:

```bash
flutter run --dart-define=KLIPY_API_KEY=your_key_here
```

`StoryEditor` applies `mediaApiKeys` inside `initState()` and `didUpdateWidget()` (never inside `build()`).

---

## 3. Theme Without Forking (`StoryThemeData`)

Register `StoryThemeData` in `MaterialApp.theme.extensions` to override accent, surface, sheet background, ink colors, corner radii, and blur sigma across glass surfaces, buttons, modals, toggles, rail accents, sticker cards, and layer rows:

```dart
MaterialApp(
  theme: ThemeData.dark().copyWith(
    extensions: const [
      StoryThemeData(
        primaryAccent: Color(0xFFFF3366),
        primaryAccentGlow: Color(0xFFFF668C),
        surface: Color(0xFF18181D),
        sheetBackground: Color(0xE6141418),
        cardRadius: 20,
        sheetRadius: 28,
        blurSigma: 20,
      ),
    ],
  ),
  home: StoryEditor(controller: controller),
);
```

---

## 4. Replace Any UI Surface (`StoryEditorBuilders`)

Override only the parts you want to change:

| Builder slot | Replaces |
| --- | --- |
| `railBuilder` | Right-side floating vertical toolbar in `StoryEditor` |
| `bottomActionBuilder` | Bottom-right Send/Next CTA button in `StoryEditor` |
| `widgetsSheetBuilder` | Widgets / Stickers bottom sheet |
| `layerWrapperBuilder` | Wrapper around every layer rendered on `StoryCanvas` |
| `timelineBuilder` | Full `VideoTimelineScreen` |
| `exportSheetBuilder` | `ExportSettingsSheet` |
| `ownerInsightsBuilder` | `StoryOwnerInsightsSheet` |
| `loadingBuilder` | `StoryLoadingView` |
| `errorBuilder` | `StoryErrorView` |

```dart
StoryEditorConfig(
  builders: StoryEditorBuilders(
    bottomActionBuilder: (ctx, controller, onPreview) => FilledButton(
      onPressed: onPreview,
      child: const Text('Post'),
    ),
  ),
)
```

---

## 5. Custom Export Backend (`StoryExporter`)

Use `CompositedStoryExporter` for PNG + editable `.story.json` + optional FFmpeg/native MP4 encoding, or implement `StoryExporter` directly:

```dart
final exporter = CompositedStoryExporter(
  captureKey: myRepaintBoundaryKey, // required for PNG snapshots
  pixelRatio: 2.0,
  videoEncoder: (plan, onProgress) async {
    // plan.format, plan.filterId, plan.effectId, plan.backgroundRef,
    // plan.projectJsonPath, plan.planPath
    final outPath = await runMyFfmpegEncoder(plan, onProgress);
    return StoryExportResult.ok(outputPath: outPath, mimeType: 'video/mp4');
  },
);
```

---

## 6. Addons & Tools

`AddonManager` isolates thrown exceptions and enforces declared permissions (`editorRead`, `editorWrite`, `uiRegister`) at runtime. When an addon forgets a permission, `AddonPermissionDeniedException` is thrown and recorded in `AddonManager.instance.getError(id)`.

- Register an `EditorTool` in `ToolRegistry.instance` and it appears automatically as a pill in the Widgets sheet (respecting `isAvailable`).
- Register a `StoryEditorAddon` in `AddonManager.instance` and an **Addons** toggle item appears automatically in the expanded editor rail.
- Push a custom widget into `UISlotSystem.instance.register('editor-toolbar', ...)` to render it inside the Widgets sheet slot.
