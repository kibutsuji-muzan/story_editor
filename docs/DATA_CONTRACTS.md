# Data Contracts (What Your App / Backend Must Handle)

`storia_sdk` has **no built-in backend, no database, no CDN, and no hardcoded 24-hour story expiry**. That means your app can connect it to Firebase, Supabase, REST, GraphQL, WebSockets, or local storage.

This guide shows the exact 6 data flows using real JSON captured from our live two-device test (Android phone `A001` as Owner, tablet `SM-X115` as Viewer).

---

## 1. Publish a story (Owner -> Backend)

When the user taps Send in `StoryEditor`, grab the serialized layers from `PluginRegistry` and upload your background media (or gradient colors) to your server/storage.

```dart
final registry = PluginRegistry.builtIn();
final payload = {
  'id': 'story_${DateTime.now().millisecondsSinceEpoch}',
  'authorId': currentUser.id,
  'authorName': currentUser.name,
  'avatarUrl': currentUser.avatarUrl,
  'filterId': controller.activeFilterId,
  'effectId': controller.activeEffectId,
  'mediaUrl': uploadedMediaUrl, // or gradientColors if no photo/video
  'isVideo': controller.state.background?.type == MediaType.video,
  'durationSeconds': 6,
  'layers': controller.layers.map((l) => registry.toJson(l)).toList(),
  'postedAt': DateTime.now().toUtc().toIso8601String(),
  // Optional: add expiresAt if you want 24h expiry. The SDK never forces one.
};
```

### Real captured JSON from our two-device demo

```json
{
  "id": "story_1798279288495",
  "authorName": "Kaifi (Owner)",
  "filterId": null,
  "effectId": null,
  "gradientColors": [4279310375, 4280110808, 4278914842],
  "layers": [
    {
      "widget": "polls",
      "key": "poll_live_1",
      "question": "Ship storia_sdk?",
      "options": ["Yes", "Ship now"],
      "option1": "Yes",
      "option2": "Ship now",
      "style": "light",
      "position": [1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, -110.0, 0.0, 1.0]
    },
    {
      "widget": "emoji_slider",
      "key": "slider_live_1",
      "prompt": "Rate the editor",
      "emoji": "🔥",
      "value": 0.72,
      "style": "light",
      "position": [1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 75.0, 0.0, 1.0]
    },
    {
      "widget": "reaction",
      "key": "react_live_1",
      "emoji": "🔥",
      "style": "dark",
      "position": [1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 210.0, 0.0, 1.0]
    }
  ],
  "postedAt": "2026-12-26T10:01:28.574907+00:00"
}
```

> Tip: `position` is a standard 16-element `Matrix4` array. Notice `polls` still includes legacy `option1`/`option2` alongside `options[]` for backward compatibility.

---

## 2. Load stories into the Viewer (Backend -> Viewer)

Convert each stored story row into a `StoryFeedItem` containing one or more `StorySegmentItem`s. Deserialize `layers` with the same `PluginRegistry` (including any custom plugins your app registered):

```dart
final layers = (json['layers'] as List)
    .map((item) => registry.fromJson(Map<String, dynamic>.from(item)))
    .whereType<EditorLayer>()
    .toList();

final feedItem = StoryFeedItem(
  id: json['id'],
  authorName: json['authorName'],
  subtitle: '2m ago',
  avatarUrl: json['avatarUrl'],
  isSeen: seenStoryIds.contains(json['id']),
  segments: [
    StorySegmentItem(
      id: 'seg_${json['id']}',
      mediaUrl: json['mediaUrl'],
      layers: layers,
      filterId: json['filterId'],
      effectId: json['effectId'],
      duration: Duration(seconds: json['durationSeconds'] ?? 6),
      isVideo: json['isVideo'] == true,
      placeholderGradient: const [Color(0xFF111827), Color(0xFF1D4ED8)],
    ),
  ],
);
```

---

## 3. Track views and "seen" state (Viewer -> Backend)

When a viewer opens a story segment, store a view record deduped by `(storyId, viewerId)` (or `(segmentId, viewerId)`):

```json
{
  "storyId": "story_1798279288495",
  "viewerId": "tablet_sm_x115",
  "name": "SM-X115 Viewer",
  "avatarUrl": null,
  "viewedAt": "2026-12-26T10:01:29Z"
}
```

Use those rows to set `isSeen` on `StoryFeedItem` in the Stories Home bar and to populate `StoryOwnerInsights.viewers`.

---

## 4. Handle interactive widget events (`onWidgetInteraction`)

Whenever a viewer interacts with a widget inside `StoryViewerScreen`, the SDK fires:

```dart
StoryWidgetInteraction(
  layerId: event.layerId,
  widgetType: event.widgetType,
  payload: event.payload,
)
```

Save each event keyed by `(storyId, layerId, viewerId)`. Here are the exact payloads emitted by every built-in widget:

| `widgetType` | `payload` shape | Behavior in Viewer |
| --- | --- | --- |
| `polls` | `{"optionIndex": int, "optionLabel": String}` | Locks after voting (one-shot) and animates `%` bars. |
| `question` | `{"answer": String}` | Locks after submitting the answer. |
| `emoji_slider` | `{"value": double (0.0..1.0), "emoji": String}` | Locks on release and triggers an emoji burst. |
| `reaction` | `{"emoji": String}` | Repeatable tap; triggers an emoji burst every tap. |
| `countdown` | `{"reminded": bool}` | Toggles reminder state. |
| `link` | Triggered via `onLinkTap(String url)` | Open URL with `url_launcher` or your router. |
| `location` | Triggered via `onLocationTap(LocationLayer loc)` | Open map or show place sheet. |
| Custom plugin | Whatever `Map<String, dynamic>` you pass to `interaction.emit(...)` | Defined by your plugin. |

---

## 5. Handle story replies and heart reactions

Pass callbacks directly to `StoryViewerScreen`:

- `onReaction: ()` — called when the viewer taps the bottom heart button. Increment your reaction count and attach `reactionEmoji` to that viewer's row.
- `onReply: (String message)` — called when the viewer sends a message in the reply bar. Store it and forward it into your DM / chat system.

---

## 6. Build Owner Insights (Backend -> Owner View)

Aggregate the views, reactions, replies, and widget responses on your backend (or locally for previews) and pass a `StoryOwnerInsights` object into `StoryOwnerView`:

```json
{
  "viewCount": 1,
  "reactionCount": 2,
  "replyCount": 0,
  "viewers": [
    {
      "id": "tablet_sm_x115",
      "name": "SM-X115 Viewer",
      "subtitle": "Just now",
      "reactionEmoji": "🔥",
      "hasReplied": false
    }
  ],
  "widgetResponses": [
    {
      "layerId": "poll_live_1",
      "widgetType": "polls",
      "title": "Poll",
      "summary": "1 vote(s)",
      "entries": [
        { "label": "Yes", "value": "100%", "fraction": 1.0 }
      ]
    },
    {
      "layerId": "slider_live_1",
      "widgetType": "emoji_slider",
      "title": "🔥 Slider",
      "summary": "1 response(s)",
      "entries": [
        { "label": "SM-X115 Viewer", "value": "100%", "fraction": 1.0 }
      ]
    }
  ]
}
```

Pass it directly:

```dart
StoryOwnerView(
  story: publishedStory,
  insights: insights,
  onAddMore: () => openEditor(),
  onSaveSegment: () => saveLocally(),
  onShareSegment: () => shareStory(),
  onDeleteSegment: () => deleteStory(),
)
```

---

## Extra things your app owns

- **OS permissions:** Camera, microphone, photos/media, and location (`ImagePlugin.hasMediaAccess` lets you tell the photo stack preview whether photo access is already granted).
- **Camera capture:** Use `camera`, `camerawesome`, or your native camera, then call `controller.setBackground(FileMediaSource(file, type: ...))`.
- **Media hosting / CDN:** Upload images/videos to S3, Firebase Storage, Supabase Storage, or your own server.
- **GIF / Sticker API keys:** Supply your own keys via `MediaApiKeys` (never committed to git).
- **Video encoding (MP4 / MOV):** Pass a `videoEncoder` callback (for example FFmpeg) to `CompositedStoryExporter`.
