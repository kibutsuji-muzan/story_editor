import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storia_sdk/editor.dart' as editor;
import 'package:storia_sdk/owner.dart' as owner;
import 'package:storia_sdk/viewer.dart' as viewer;

void main() {
  testWidgets('editor, viewer, and owner entry points work independently', (tester) async {
    final controller = editor.StoryEditorController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(home: editor.StoryEditor(controller: controller)),
    );
    expect(find.byType(editor.StoryEditor), findsOneWidget);

    const sampleStory = viewer.StoryFeedItem(
      id: 's1',
      authorName: 'Alex',
      segments: [
        viewer.StorySegmentItem(id: 'seg1', title: 'Hello'),
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(home: viewer.StoryViewerScreen(story: sampleStory)),
    );
    expect(find.byType(viewer.StoryViewerScreen), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: owner.StoryOwnerView(
          story: sampleStory,
          insights: owner.StoryOwnerInsights(viewCount: 12),
        ),
      ),
    );
    expect(find.byType(owner.StoryOwnerView), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
  });
}
