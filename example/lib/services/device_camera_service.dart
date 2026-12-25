import 'dart:async';
import 'package:camera/camera.dart' as cam;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:story_editor/story_editor.dart';

/// Real hardware camera implementation backed by `package:camera` (kept in `example/`).
class DeviceCameraService implements CameraService {
  final ValueNotifier<CameraState> _stateNotifier =
      ValueNotifier(const CameraState());
  List<cam.CameraDescription> _cameras = const [];
  cam.CameraController? _controller;
  Timer? _recordingTimer;
  DateTime? _recordingStart;
  bool _disposed = false;

  @override
  ValueListenable<CameraState> get state => _stateNotifier;

  @override
  CameraState get currentState => _stateNotifier.value;

  @override
  Future<void> initialize({CameraLens initialLens = CameraLens.back}) async {
    try {
      _cameras = await cam.availableCameras();
      if (_cameras.isEmpty) {
        _stateNotifier.value = currentState.copyWith(
          error: 'No camera hardware found on this device.',
        );
        return;
      }
      await _startLens(initialLens);
    } catch (e) {
      debugPrint('[DeviceCameraService] initialize failed: $e');
      _stateNotifier.value = currentState.copyWith(error: e.toString());
    }
  }

  Future<void> _startLens(CameraLens lens) async {
    final targetDir = lens == CameraLens.front
        ? cam.CameraLensDirection.front
        : cam.CameraLensDirection.back;
    final desc = _cameras.firstWhere(
      (c) => c.lensDirection == targetDir,
      orElse: () => _cameras.first,
    );

    final previous = _controller;
    _controller = null;
    if (previous != null) {
      await previous.dispose();
    }

    final next = cam.CameraController(
      desc,
      cam.ResolutionPreset.high,
      enableAudio: true,
    );
    _controller = next;
    await next.initialize();
    if (_disposed) {
      await next.dispose();
      return;
    }

    final minZoom = await next.getMinZoomLevel();
    final maxZoom = await next.getMaxZoomLevel();
    await next.setFlashMode(_toCamFlash(currentState.flashMode));

    _stateNotifier.value = currentState.copyWith(
      isInitialized: true,
      lens: desc.lensDirection == cam.CameraLensDirection.front
          ? CameraLens.front
          : CameraLens.back,
      minZoom: minZoom,
      maxZoom: maxZoom,
      zoomLevel: minZoom <= 1.0 && maxZoom >= 1.0 ? 1.0 : minZoom,
      error: null,
    );
  }

  cam.FlashMode _toCamFlash(CameraFlash mode) => switch (mode) {
        CameraFlash.off => cam.FlashMode.off,
        CameraFlash.on => cam.FlashMode.always,
        CameraFlash.auto => cam.FlashMode.auto,
        CameraFlash.torch => cam.FlashMode.torch,
      };

  @override
  Widget? buildPreview(BuildContext context) {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return null;
    final previewSize = ctrl.value.previewSize;
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: previewSize?.height ?? 1080,
          height: previewSize?.width ?? 1920,
          child: cam.CameraPreview(ctrl),
        ),
      ),
    );
  }

  @override
  Future<MediaAsset> takePicture() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) {
      throw StateError('Camera is not initialized');
    }
    final file = await ctrl.takePicture();
    final ts = DateTime.now().millisecondsSinceEpoch;
    return MediaAsset(
      id: 'photo_$ts',
      type: MediaAssetType.image,
      source: MediaAssetSource.camera,
      url: file.path,
      thumbnail: file.path,
      metadata: {
        'lens': currentState.lens.name,
        'flash': currentState.flashMode.name,
        'zoom': currentState.zoomLevel,
      },
    );
  }

  @override
  Future<void> startVideoRecording() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || ctrl.value.isRecordingVideo) {
      return;
    }
    await ctrl.startVideoRecording();
    _recordingStart = DateTime.now();
    _stateNotifier.value = currentState.copyWith(
      isRecording: true,
      recordingDuration: Duration.zero,
    );
    _recordingTimer?.cancel();
    _recordingTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final start = _recordingStart;
      if (start == null) return;
      _stateNotifier.value = currentState.copyWith(
        recordingDuration: DateTime.now().difference(start),
      );
    });
  }

  @override
  Future<MediaAsset> stopVideoRecording() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isRecordingVideo) {
      throw StateError('No active video recording');
    }
    final duration = currentState.recordingDuration;
    final file = await ctrl.stopVideoRecording();
    _stateNotifier.value = currentState.copyWith(
      isRecording: false,
      recordingDuration: Duration.zero,
    );
    final ts = DateTime.now().millisecondsSinceEpoch;
    return MediaAsset(
      id: 'video_$ts',
      type: MediaAssetType.video,
      source: MediaAssetSource.camera,
      url: file.path,
      duration: duration,
      metadata: {
        'lens': currentState.lens.name,
        'durationMs': duration.inMilliseconds,
      },
    );
  }

  @override
  Future<void> switchCamera() async {
    if (_cameras.length < 2) return;
    final nextLens = currentState.lens == CameraLens.back
        ? CameraLens.front
        : CameraLens.back;
    await _startLens(nextLens);
  }

  @override
  Future<void> setFlashMode(CameraFlash mode) async {
    final ctrl = _controller;
    _stateNotifier.value = currentState.copyWith(flashMode: mode);
    if (ctrl != null && ctrl.value.isInitialized) {
      try {
        await ctrl.setFlashMode(_toCamFlash(mode));
      } catch (e) {
        debugPrint('[DeviceCameraService] setFlashMode ignored: $e');
      }
    }
  }

  @override
  Future<void> toggleFlash() {
    final nextFlash = switch (currentState.flashMode) {
      CameraFlash.off => CameraFlash.on,
      CameraFlash.on => CameraFlash.auto,
      CameraFlash.auto => CameraFlash.torch,
      CameraFlash.torch => CameraFlash.off,
    };
    return setFlashMode(nextFlash);
  }

  @override
  Future<void> setZoom(double zoom) async {
    final clamped = zoom.clamp(currentState.minZoom, currentState.maxZoom);
    _stateNotifier.value = currentState.copyWith(zoomLevel: clamped);
    final ctrl = _controller;
    if (ctrl != null && ctrl.value.isInitialized) {
      try {
        await ctrl.setZoomLevel(clamped);
      } catch (e) {
        debugPrint('[DeviceCameraService] setZoom ignored: $e');
      }
    }
  }

  @override
  Future<void> setExposure(double offset) async {
    final clamped = offset.clamp(-2.0, 2.0);
    _stateNotifier.value = currentState.copyWith(exposureOffset: clamped);
    final ctrl = _controller;
    if (ctrl != null && ctrl.value.isInitialized) {
      try {
        await ctrl.setExposureOffset(clamped);
      } catch (e) {
        debugPrint('[DeviceCameraService] setExposure ignored: $e');
      }
    }
  }

  @override
  Future<void> setFocusPoint(double x, double y) async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    try {
      await ctrl.setFocusPoint(Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0)));
    } catch (_) {
      // Some lenses don't expose tap-to-focus.
    }
  }

  @override
  void toggleGrid() {
    _stateNotifier.value = currentState.copyWith(
      isGridEnabled: !currentState.isGridEnabled,
    );
  }

  @override
  void setTimer(int seconds) {
    _stateNotifier.value = currentState.copyWith(timerSeconds: seconds);
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _recordingTimer?.cancel();
    await _controller?.dispose();
    _controller = null;
    _stateNotifier.dispose();
  }
}
