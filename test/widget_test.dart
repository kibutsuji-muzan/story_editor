import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  testWidgets('StoryEditor renders close button and calls onTapClose', (WidgetTester tester) async {
    final controller = StoryEditorController();
    bool closeTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: StoryEditor(
          controller: controller,
          onTapClose: () {
            closeTapped = true;
          },
        ),
      ),
    );

    // Verify close button is present by finding the IconButton with the close tooltip
    final closeFinder = find.byTooltip('Close');
    expect(closeFinder, findsOneWidget);

    // Tap the close button
    await tester.tap(closeFinder);
    await tester.pump();

    // Verify callback was triggered
    expect(closeTapped, isTrue);
  });

  testWidgets('Dragging layer near trash can removes it on release', (WidgetTester tester) async {
    final controller = StoryEditorController();
    controller.addLayer(TextLayer(id: 'text_1', text: 'Drag Me'));

    await tester.pumpWidget(
      MaterialApp(
        home: StoryEditor(
          controller: controller,
        ),
      ),
    );

    expect(controller.layers.length, 1);

    // Find the layer
    final textFinder = find.text('Drag Me');
    expect(textFinder, findsOneWidget);

    // Drag the layer to the bottom center (trash can location)
    // The screen size is 800x600 by default in tests.
    // We drag it from its initial center to the bottom center.
    await tester.drag(textFinder, Offset(0.0, 250.0));
    await tester.pumpAndSettle();

    // The layer should be removed from the controller on release
    expect(controller.layers.length, 0);
  });

  testWidgets('Layer snaps in, stays snapped on small drag, and snaps out on large drag', (WidgetTester tester) async {
    final controller = StoryEditorController();
    controller.addLayer(TextLayer(id: 'text_1', text: 'Drag Me'));

    await tester.pumpWidget(
      MaterialApp(
        home: StoryEditor(
          controller: controller,
        ),
      ),
    );

    final textFinder = find.text('Drag Me');
    final startLoc = tester.getCenter(textFinder);

    final gesture = await tester.startGesture(startLoc);
    
    // Drag down smoothly to the trash can zone (250 pixels down)
    for (int i = 0; i < 25; i++) {
      await gesture.moveBy(const Offset(0.0, 10.0));
      await tester.pump();
    }

    // The layer state should now be snapped. We verify this by looking for the
    // scaled state (scale: 0.3) of AnimatedScale.
    final scaleFinder = find.descendant(
      of: find.byType(LayerFrame),
      matching: find.byType(AnimatedScale),
    );
    final AnimatedScale scaleWidget = tester.widget(scaleFinder);
    expect(scaleWidget.scale, 0.3); // Verify snapped scale is active

    // Move slightly (less than 40 pixel critical snap out threshold)
    for (int i = 0; i < 3; i++) {
      await gesture.moveBy(const Offset(0.0, 5.0));
      await tester.pump();
    }
    
    final scaleWidget2 = tester.widget<AnimatedScale>(scaleFinder);
    expect(scaleWidget2.scale, 0.3); // Should still be snapped

    // Move significantly upward out of the delete zone -> snaps out.
    for (int i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0.0, -15.0));
      await tester.pump();
    }

    final scaleWidget3 = tester.widget<AnimatedScale>(scaleFinder);
    expect(scaleWidget3.scale, 1.0); // Should snap out (scale restored to 1.0)

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('Dragging tall layer snaps when pointer enters bin even if center is outside', (WidgetTester tester) async {
    final controller = StoryEditorController();
    // Large multi-line text so grabbing the bottom puts the pointer ~120px below the widget center.
    controller.addLayer(
      TextLayer(
        id: 'tall_1',
        text: 'Line 1\nLine 2\nLine 3\nLine 4\nLine 5\nLine 6\nLine 7',
        fontSize: 32,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: StoryEditor(controller: controller)),
    );

    final layerFinder = find.textContaining('Line 7');
    final rect = tester.getRect(layerFinder);
    final grabBottom = Offset(rect.center.dx, rect.bottom - 12);
    // Test viewport is 800x600; bottom bin center is around (400, 524).
    final pointerTarget = const Offset(400, 530);

    final gesture = await tester.startGesture(grabBottom);
    await gesture.moveTo(pointerTarget);
    await tester.pump();
    expect(controller.trashCan.isSnapped, isTrue);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.layers, isEmpty);
  });

  test('TrashCanController snaps if either center or pointer is inside delete zone', () {
    final trash = TrashCanController();
    addTearDown(trash.dispose);
    const zone = Rect.fromLTWH(340, 464, 120, 120); // center (400, 524)

    expect(
      TrashCanController.isPointInDeleteZone(const Offset(400, 524), zone),
      isTrue,
    );
    expect(
      TrashCanController.isPointInDeleteZone(const Offset(400, 300), zone),
      isFalse,
    );
  });

  testWidgets('Pre-translated scaled layer snaps dead-center onto trash bin', (WidgetTester tester) async {
    final controller = StoryEditorController();
    final startTransform = TransformData(
      matrix: Matrix4.identity()
        ..setTranslationRaw(-110, 40, 0)
        ..scaleByDouble(4.0, 4.0, 1.0, 1.0),
    );
    controller.addLayer(
      StickerLayer(id: 'big_fire', url: '🔥', transform: startTransform),
    );

    await tester.pumpWidget(
      MaterialApp(home: StoryEditor(controller: controller)),
    );

    final startLoc = tester.getCenter(find.text('🔥'));
    final gesture = await tester.startGesture(startLoc);
    await gesture.moveTo(const Offset(400, 524));
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(controller.trashCan.isSnapped, isTrue);
    final snappedCenter = tester.getCenter(find.text('🔥'));
    final binCenter = controller.trashCan.resolveDeleteZone(
      tester.element(find.byType(StoryEditor)),
    ).center;
    expect(snappedCenter.dx, closeTo(binCenter.dx, 3.0));
    expect(snappedCenter.dy, closeTo(binCenter.dy, 3.0));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.layers, isEmpty);
  });
}
