import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('StoryPreviewScreen Widget Tests', () {
    late StoryEditorController controller;

    setUp(() {
      controller = StoryEditorController();
      controller.addLayer(TextLayer(id: 'prev_1', text: 'Preview Story Text'));
    });

    tearDown(() {
      controller.dispose();
    });

    testWidgets('StoryPreviewScreen renders playback header and export buttons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: StoryPreviewScreen(
            controller: controller,
            activeFilterId: 'clarendon',
            activeEffectId: 'vignette',
            animateProgress: false,
            onExportSnapshot: () async => '/tmp/story_test.png',
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Your Story'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('JSON'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);

      // Tap Save
      await tester.tap(find.text('Save'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Story Exported!'), findsOneWidget);
      await tester.tap(find.text('Great!'));
      await tester.pump(const Duration(milliseconds: 200));

      // Tap JSON
      await tester.tap(find.text('JSON'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Story Document JSON'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pump(const Duration(milliseconds: 200));
    });
  });
}
