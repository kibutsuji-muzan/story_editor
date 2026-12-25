# Story Editor SDK — Obsidian Liquid Glass Design System (v3)

> **Status:** Penpot Redesign Contract (remembered theme for all future UI work in this package).
> **Penpot file:** `New File 6` (`https://design.penpot.app/?screen=workspace&team-id=7d3e61e0-34c6-81f6-8009-0424f6744e04&file-id=abd6e11f-0a53-80b6-8009-1ec5272e894a`)
> **Penpot page:** `Story Editor v3 · Liquid Glass (iOS)`
> **Penpot token set:** `Story Editor v3 Glass` (theme: `Liquid Glass Dark`)

> **Honesty note:** Apple Liquid Glass is Apple-platform-only. This package approximates it cross-platform in Flutter using `BackdropFilter(ImageFilter.blur)`, multi-stop specular `LinearGradient` fills, inner 1px rim gradients, tinted soft outer shadows, and solid-fill fallbacks for reduced-transparency settings.

---

## 1. Visual Thesis

Cool-neutral obsidian dark-room chrome overlaid with minimal, iOS-authentic translucent **Liquid Glass** pills and sheets—zero clutter, crisp specular hairlines, and a single locked **iOS System Azure (`#0A84FF`)** accent—so the user's story canvas always commands full visual focus.

### Will-Not List (Anti-Slop Guardrails)
- No AI-purple/indigo glows, neon mesh gradients, or rainbow borders on static chrome.
- No nested bordered cards inside bordered panels; separate with spacing, material weight, or a subtle `0.08` white hairline.
- No decorative monospace on UI labels/buttons—`JetBrains Mono` is strictly for tabular numbers (`00:30`, `38 px`, `1.0×`).
- No selection borders or corner handles around canvas layers (per repo UX rules).
- No bottom sheet inside the drawing mode.
- No duplicate ghost text behind transparent text editing (`Hero` keeps one visible instance).
- No permanent "Add caption" button (tapping empty canvas opens text editing).

---

## 2. Color Tokens (`Story Editor v3 Glass`)

| Token | Hex | Opacity / Usage |
|-------|-----|-----------------|
| `v3.surface.void` | `#050507` | App/device outer frame |
| `v3.surface.obsidian` | `#0A0A0D` | Editor background base |
| `v3.surface.elevated` | `#151519` | Solid fallback when blur/transparency reduced |
| `v3.glass.scrim` | `#07070A` | `0.46–0.56` dimming scrim for modal sheets / text edit |
| `v3.ink.primary` | `#FFFFFF` | Primary labels & icons |
| `v3.ink.secondary` | `#C4C4CC` | Subtitles, inactive tabs, artist metadata |
| `v3.ink.tertiary` | `#8E8E98` | Placeholders, section labels, hints |
| `v3.ink.inverse` | `#09090C` | Text/icons on light frosted pills |
| `v3.accent.azure` | `#0A84FF` | **Single locked primary accent** (send CTA, active sliders, done check, caret) |
| `v3.accent.azureGlow` | `#409CFF` | Active mono readouts & gradient highlight |
| `v3.semantic.friends` | `#30D158` | Close Friends indicator badge only |
| `v3.semantic.trimPink` | `#FF375F` | Audio clip start/end markers |
| `v3.semantic.amber` | `#FFD60A` | Highlights / warnings / optional story ring |
| `v3.semantic.danger` | `#FF453A` | Destructive trash / clear / error states |

---

## 3. Liquid Glass Material Tiers (Flutter Recipe)

| Tier | Blur (`sigma`) | Gradient Fill (top-left → bottom-right) | Specular Rim | Shadow | Use |
|------|---------------|-----------------------------------------|--------------|--------|-----|
| `thin` | `16` | `#FFFFFF @ 0.26` → `#1B1B22 @ 0.42` → `#0E0E12 @ 0.50` | `1px #FFFFFF @ 0.28` | `y:8 blur:24 #000 @ 0.32` + inner top `1px #FFF @ 0.36` | Chips, search field, subtle pills, expanded rail buttons |
| `regular` | `24` | `#2D2D36 @ 0.58` → `#15151B @ 0.66` → `#0E0E13 @ 0.72` | `1px #FFFFFF @ 0.22` | `y:10 blur:28 #000 @ 0.42` + inner top `1px #FFF @ 0.30` | Right rail, audio pill, toolbars, draw HUD pills |
| `thick` | `32` | `#22222A @ 0.86` → `#121217 @ 0.92` | `1px #FFFFFF @ 0.18` | `y:18 blur:48 #000 @ 0.58` + inner top `1px #FFF @ 0.22` | Bottom sheets, keyboard overlay, modals |
| `light` | `18` | `#FFFFFF @ 0.98` → `#EDEDF2 @ 0.92` | `1px #FFFFFF @ 0.90` | `y:6 blur:16 #000 @ 0.22` | Active tab pill, active brush, white widget pills |
| `azure` | `18` | `#4DA6FF @ 0.98` → `#0A84FF @ 0.98` → `#0066CC @ 1.0` | `1px #8EC8FF @ 0.65` | `y:8 blur:24 #0A84FF @ 0.45` + inner top `1.5px #FFF @ 0.55` | Primary Send / Done CTAs |

```dart
// Reference Flutter implementation skeleton (lib/src/widgets/hud_primitives.dart)
ClipRRect(
  borderRadius: BorderRadius.circular(radius),
  child: BackdropFilter(
    filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: glassGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: rimAlpha), width: 1),
        boxShadow: glassShadows,
      ),
      child: child,
    ),
  ),
);
```

**Reduced transparency fallback:** Replace `BackdropFilter` + gradient with solid `#151519` (`v3.surface.elevated`) and `1px Colors.white.withValues(alpha: 0.16)` border.

---

## 4. Typography & Radii Scale

- **UI Typeface:** `DM Sans` (system SF Pro fallback on iOS/macOS when configured).
  - Display Title: `28px / w700 / -0.8 tracking`
  - Sheet Heading: `18px / w600 / -0.3 tracking`
  - Body / Metadata: `14px / w400–500 / 0 tracking`
  - Pill / Chip Label: `13.5px / w600 / 0 tracking`
  - Micro Label: `10–11px / w500`
- **Tabular Mono:** `JetBrains Mono` (`tabularFigures`) — strictly timestamps (`00:30`), font size (`38 px`), stroke width (`14px`), zoom (`1.0×`).
- **Editorial Story Fonts:** `Playfair Display` (Classic), `Caveat` (Script), `Pacifico` (Dazzle), `DM Sans` (Modern), `JetBrains Mono` (Mono).
- **Icons:** Single icon family (`lucide_icons_flutter`, `strokeWidth: 1.75–2.0`). Never mix icon families or use emojis as UI icons.
- **Concentric Corner Radii:**
  - `device`: `46` · `sheet`: `32–34` · `card`: `20–22` · `chip`: `14–20` · `control`: `12` · `pill`: `999`
- **Spacing:** `4 / 8 / 12 / 16 / 24 / 32`. Minimum interactive touch target: `44 × 44px`.

---

## 5. Fluid Motion & Accessibility Physics

| Interaction | Spring / Timing | Behavior |
|-------------|-----------------|----------|
| Default UI | `damping: 1.0`, `response: 0.35s` | Critically damped, no decorative bounce |
| Bottom sheet / rail expand | `damping: 0.85`, `response: 0.32s` | Canvas behind scales `1.0 → 0.94` with `radius: 28` |
| Horizontal effect swipe / flick | `damping: 0.80`, `response: 0.38s` | Live wipe seam tracks finger 1:1; momentum chooses next/prev |
| Press feedback | `scale(0.95)`, `110ms` ease-out | Instant on pointer-down (never wait for tap-up) |
| Text Hero transition | Shared `Hero(tag: layer.id)` | Underlying canvas layer opacity `0.0` (kept mounted) |
| Reduced motion | `160ms` cross-fade | Drop overshoot, slides, and parallax |

---

## 6. Screen Map (Ref → Penpot → Flutter Implementation Target)

| Penpot Board | Ref Image | Key UX / Implementation Target |
|--------------|-----------|--------------------------------|
| `00 · Liquid Glass Design System` | All | `lib/src/themes/story_design_tokens.dart`, `lib/src/themes/editor_theme.dart`, `lib/src/widgets/hud_primitives.dart` |
| `01 · Editor (Collapsed)` | Music pill + collapsed rail | `lib/src/editor/story_editor.dart`, `editor_toolbar.dart` — 5-icon frosted vertical rail + chevron, top audio pill, bottom `Your story` / `Close Friends` / glossy azure send |
| `02 · Editor (Expanded Rail)` | Expanded labeled rail | Frosted side labels (`Text`, `Widgets`, `Music`, `Filters & FX`, `Draw`, `Safe zone`, `Layers`, `Timeline`, `Save`, `More`) over feathered scrim |
| `03 · Widgets & Stickers Sheet` | Stickers/widgets modal | `lib/src/ui/sheets/assets_browser_sheet.dart` — canvas peek (`0.94`), search pill, white frosted widget pills (`Location`, `Mention`, `Music`, `Photo`, `Frames`, `Questions`, `Poll`, `Countdown`, `Link`, `Cutouts`, `Hashtag`, `Addons`), horizontal sticker/GIF trays |
| `04 · Text Editor (Hero Focus)` | Text editor overlay | `lib/src/features/text/text_editor_sheet.dart` — horizontal `SIZE` slider directly above font carousel, single Hero text instance, formatting pill, quick tag pills |
| `05 · Drawing Overlay` | Clean canvas draw | `lib/src/features/drawing/drawing_canvas_overlay.dart` — zero bottom sheet, left vertical color rail, right vertical stroke-width slider + `px` pill, bottom horizontal closable brush bar (`Pen`, `Marker`, `Neon`, `Erase`) |
| `06a · Effect Swipe Split` | Horizontal split wipe | `lib/src/editor/story_canvas.dart` — live vertical split preview on horizontal swipe + transient glass badge |
| `06b · Effects Carousel` | Centered effect ring | `lib/src/ui/sheets/filters_effects_sheet.dart` — glossy double-ring shutter selector flanking circular effect previews |
| `07 · Music Picker Sheet` | Track list sheet | `lib/src/features/music/` — search pill, segmented tabs (`For you`, `Trending`, `Saved`, `Original`), clean 7-row track list with album art + tabular duration |
| `08 · Music Trim & Waveform` | Audio trim overlay | `lib/src/features/music/` — album art + color wheel, style pills, clip-marker scrubber, `30` duration badge, glowing gradient waveform window |
