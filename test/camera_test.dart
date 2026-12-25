import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('Camera System Tests', () {
    late SimulatedCameraService service;
    late CameraController controller;

    setUp(() {
      service = SimulatedCameraService();
      controller = CameraController(service: service);
    });

    tearDown(() {
      controller.dispose();
    });

    test('Camera initialization sets default state', () async {
      await controller.initialize();
      expect(controller.state.isInitialized, isTrue);
      expect(controller.state.lens, CameraLens.back);
      expect(controller.state.flashMode, CameraFlash.off);
      expect(controller.state.zoomLevel, 1.0);
      expect(controller.state.isRecording, isFalse);
    });

    test('Photo capture returns valid image MediaAsset', () async {
      await controller.initialize();
      final photo = await controller.takePhoto();

      expect(photo, isNotNull);
      expect(photo!.type, MediaAssetType.image);
      expect(photo.source, MediaAssetSource.camera);
      expect(photo.url, isNotEmpty);
      expect(photo.metadata['lens'], 'back');
    });

    test('Video recording lifecycle updates state and produces video MediaAsset', () async {
      await controller.initialize();

      expect(controller.state.isRecording, isFalse);
      await controller.startRecording();
      expect(controller.state.isRecording, isTrue);

      await Future.delayed(const Duration(milliseconds: 250));
      expect(controller.state.recordingDuration.inMilliseconds, greaterThan(0));

      final video = await controller.stopRecording();
      expect(controller.state.isRecording, isFalse);
      expect(video, isNotNull);
      expect(video!.type, MediaAssetType.video);
      expect(video.source, MediaAssetSource.camera);
      expect(video.duration, isNotNull);
    });

    test('Camera flip switches between front and back lenses and resets zoom', () async {
      await controller.initialize();
      await controller.setZoom(2.5);
      expect(controller.state.zoomLevel, 2.5);

      await controller.flipCamera();
      expect(controller.state.lens, CameraLens.front);
      expect(controller.state.zoomLevel, 1.0);

      await controller.flipCamera();
      expect(controller.state.lens, CameraLens.back);
    });

    test('Flash mode toggling cycles through all modes', () async {
      await controller.initialize();
      expect(controller.state.flashMode, CameraFlash.off);

      await controller.toggleFlash();
      expect(controller.state.flashMode, CameraFlash.on);

      await controller.toggleFlash();
      expect(controller.state.flashMode, CameraFlash.auto);

      await controller.toggleFlash();
      expect(controller.state.flashMode, CameraFlash.torch);

      await controller.toggleFlash();
      expect(controller.state.flashMode, CameraFlash.off);
    });

    test('Zoom level is clamped within boundaries', () async {
      await controller.initialize();
      await controller.setZoom(10.0);
      expect(controller.state.zoomLevel, controller.state.maxZoom);

      await controller.setZoom(0.2);
      expect(controller.state.zoomLevel, controller.state.minZoom);
    });

    test('Grid toggle updates state', () async {
      await controller.initialize();
      expect(controller.state.isGridEnabled, isFalse);
      controller.toggleGrid();
      expect(controller.state.isGridEnabled, isTrue);
      controller.toggleGrid();
      expect(controller.state.isGridEnabled, isFalse);
    });
  });
}
