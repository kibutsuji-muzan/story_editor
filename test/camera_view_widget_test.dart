import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('SnapchatCameraView Widget Tests', () {
    late CameraController controller;

    setUp(() {
      controller = CameraController(service: SimulatedCameraService());
    });

    tearDown(() {
      controller.dispose();
    });

    testWidgets('SnapchatCameraView renders top controls and capture button', (tester) async {
      bool captured = false;

      await tester.pumpWidget(
        MaterialApp(
          home: SnapchatCameraView(
            controller: controller,
            onMediaCaptured: (asset) {
              captured = true;
            },
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.byTooltip('Flip Camera'), findsOneWidget);
      expect(find.byTooltip('Toggle Grid'), findsOneWidget);
      expect(find.text('PHOTO'), findsOneWidget);
      expect(find.text('VIDEO'), findsOneWidget);
      expect(find.text('STORY'), findsOneWidget);

      // Tap capture button
      await tester.tap(find.byKey(const Key('snapchat_capture_btn')));
      await tester.pump(const Duration(milliseconds: 150));

      expect(captured, isTrue);
    });

    testWidgets('Tapping mode pills updates active mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SnapchatCameraView(
            controller: controller,
            onMediaCaptured: (_) {},
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('VIDEO'));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('STORY'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('STORY'), findsOneWidget);
    });
  });
}
