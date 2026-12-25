import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  testWidgets('StoryPreviewScreen renders interactive compiled widgets', (tester) async {
    final events = <StoryWidgetInteraction>[];
    final controller = StoryEditorController(
      initialState: EditorState(
        layers: [
          PollsLayer(
            id: 'poll_1',
            question: 'Coffee or Matcha?',
            options: ['Coffee', 'Tea', 'Matcha'],
            transform: TransformData(
              matrix: Matrix4.identity()..translateByDouble(0, -140, 0, 1),
            ),
          ),
          CountdownLayer(
            id: 'cd_1',
            title: 'Launch Day',
            transform: TransformData(
              matrix: Matrix4.identity()..translateByDouble(0, 60, 0, 1),
            ),
          ),
        ],
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: StoryPreviewScreen(
          controller: controller,
          animateProgress: false,
          onWidgetInteraction: events.add,
        ),
      ),
    );
    await tester.pump();

    // Vote on a multi-option poll card -> locks once answered!
    await tester.tap(find.text('Matcha'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(events.where((e) => e.widgetType == 'polls').length, 1);
    expect(events.single.payload['optionLabel'], 'Matcha');
    expect(find.text('Voted: Matcha'), findsOneWidget);
    expect(find.textContaining('%'), findsNWidgets(3));

    // Trying to change vote does nothing.
    await tester.tap(find.text('Coffee'));
    await tester.pump();
    expect(events.where((e) => e.widgetType == 'polls').length, 1);
    expect(events.first.payload['optionLabel'], 'Matcha');

    // Toggle countdown reminder directly on compiled preview.
    await tester.tap(find.text('Remind me'));
    await tester.pump();
    expect(events.any((e) => e.widgetType == 'countdown' && e.payload['reminded'] == true), isTrue);
    expect(find.text('Reminder on'), findsWidgets);

    // Flush transient toast timer cleanly.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Slider release bursts emoji and locks; Question locks after submit; Reaction bursts repeatably', (tester) async {
    final events = <StoryWidgetInteraction>[];
    final controller = StoryEditorController(
      initialState: EditorState(
        layers: [
          EmojiSliderLayer(
            id: 'sl_1',
            prompt: 'Hype?',
            emoji: '🔥',
            transform: TransformData(
              matrix: Matrix4.identity()..translateByDouble(0, -170, 0, 1),
            ),
          ),
          QuestionLayer(
            id: 'q_1',
            prompt: 'Say hi',
            transform: TransformData(
              matrix: Matrix4.identity()..translateByDouble(0, -20, 0, 1),
            ),
          ),
          ReactionLayer(
            id: 'rx_1',
            emoji: '🎉',
            transform: TransformData(
              matrix: Matrix4.identity()..translateByDouble(0, 120, 0, 1),
            ),
          ),
        ],
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: StoryPreviewScreen(
          controller: controller,
          animateProgress: false,
          onWidgetInteraction: events.add,
        ),
      ),
    );
    await tester.pump();

    // Drag and release slider -> emits once, spawns multiple 🔥 emojis, locks!
    final sliderCenter = tester.getCenter(find.text('🔥'));
    await tester.dragFrom(sliderCenter, const Offset(60, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(events.where((e) => e.widgetType == 'emoji_slider').length, 1);
    expect(find.text('🔥').evaluate().length, greaterThan(1));

    // Trying to drag slider again does not emit a second event.
    await tester.dragFrom(sliderCenter, const Offset(-80, 0));
    await tester.pump();
    expect(events.where((e) => e.widgetType == 'emoji_slider').length, 1);

    // Answer question once -> locks permanently on 'Sent'.
    await tester.tap(find.text('Say hi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Hey!');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(events.where((e) => e.widgetType == 'question').length, 1);
    expect(find.text('Sent'), findsOneWidget);

    await tester.tap(find.text('Say hi'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Sent'), findsOneWidget);

    // Reaction button triggers repeatable emoji bursts.
    await tester.tap(find.text('🎉'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(events.where((e) => e.widgetType == 'reaction').length, 1);
    expect(find.text('🎉').evaluate().length, greaterThan(1));
    await tester.tap(find.text('🎉').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(events.where((e) => e.widgetType == 'reaction').length, 2);

    // Flush timers and burst animations cleanly.
    await tester.pump(const Duration(seconds: 3));
  });

  test('ReactionLayer round-trips via PluginRegistry', () {
    final registry = PluginRegistry.builtIn();
    final layer = ReactionLayer(id: 'r1', emoji: '❤️', style: StoryWidgetTheme.light);
    final restored = registry.fromJson(registry.toJson(layer)) as ReactionLayer;
    expect(restored.id, 'r1');
    expect(restored.emoji, '❤️');
    expect(restored.style, StoryWidgetTheme.light);
  });

  testWidgets('StoryViewerScreen renders compiled interactive widgets without advancing segment', (tester) async {
    final events = <StoryWidgetInteraction>[];
    final story = StoryFeedItem(
      id: 's1',
      authorName: 'Alex',
      segments: [
        StorySegmentItem(
          id: 'seg1',
          layers: [
            PollsLayer(id: 'p1', question: 'Weekend?', options: ['Beach', 'City']),
          ],
        ),
        const StorySegmentItem(id: 'seg2', title: 'Next'),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: StoryViewerScreen(
          story: story,
          onWidgetInteraction: events.add,
        ),
      ),
    );
    await tester.pump();

    // Tapping poll option votes instead of advancing to seg2.
    await tester.tap(find.text('City'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('1 of 2'), findsOneWidget);
    expect(events.single.widgetType, 'polls');
    expect(events.single.payload['optionLabel'], 'City');

    // Flush transient toast timer.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('StoryViewerScreen owner mode hides reply bar and opens Activity insights', (tester) async {
    bool deleted = false;
    final story = StoryFeedItem(
      id: 'own_1',
      authorName: 'You',
      isCurrentUser: true,
      segments: [
        StorySegmentItem(
          id: 'seg1',
          layers: [
            PollsLayer(id: 'p1', question: 'Ship it?', options: ['Yes', 'Later']),
          ],
        ),
      ],
    );
    const insights = StoryOwnerInsights(
      viewCount: 42,
      reactionCount: 9,
      replyCount: 3,
      viewers: [
        StoryViewerEntry(id: 'u1', name: 'Maya', subtitle: '2m ago', reactionEmoji: '🔥'),
        StoryViewerEntry(id: 'u2', name: 'Omar', subtitle: '5m ago', hasReplied: true),
      ],
      widgetResponses: [
        StoryWidgetResponse(
          layerId: 'p1',
          widgetType: 'polls',
          title: 'Ship it?',
          summary: '12 votes',
          entries: [
            StoryResponseEntry(label: 'Yes', value: '75%', fraction: 0.75),
            StoryResponseEntry(label: 'Later', value: '25%', fraction: 0.25),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: StoryViewerScreen(
          story: story,
          mode: StoryViewMode.owner,
          insights: insights,
          onDeleteSegment: () => deleted = true,
        ),
      ),
    );
    await tester.pump();

    // Consumer reply bar is hidden in owner mode; owner dock shows 42 views.
    expect(find.text('Send message…'), findsNothing);
    expect(find.text('42'), findsOneWidget);

    // Tapping owner viewer pill opens Activity insights sheet with Viewers & Responses.
    await tester.tap(find.text('42'));
    await tester.pumpAndSettle();
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Maya'), findsOneWidget);
    expect(find.text('Omar'), findsOneWidget);

    await tester.tap(find.textContaining('Responses'));
    await tester.pumpAndSettle();
    expect(find.text('12 votes'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete story'));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
  });

  testWidgets('StoryPreviewScreen toggles Viewer and Owner modes with live session responses', (tester) async {
    final controller = StoryEditorController(
      initialState: EditorState(
        layers: [
          PollsLayer(id: 'p_live', question: 'Vibe?', options: ['Chill', 'Hype']),
        ],
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: StoryPreviewScreen(controller: controller, animateProgress: false),
      ),
    );
    await tester.pump();

    // Vote in Viewer mode first.
    await tester.tap(find.text('Hype'));
    await tester.pump(const Duration(milliseconds: 350));

    // Switch to Owner mode -> bottom dock replaces Save/JSON/Share with Owner Activity pill.
    await tester.tap(find.text('Owner'));
    await tester.pumpAndSettle();
    expect(find.text('JSON'), findsNothing);
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Responses'));
    await tester.pumpAndSettle();
    expect(find.text('1 vote'), findsOneWidget);
    expect(find.text('Hype'), findsWidgets);

    await tester.pump(const Duration(seconds: 3));
  });
}
