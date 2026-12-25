import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'camera_service.dart';
import '../media/media_asset.dart';

/// High-fidelity simulated camera service enabling 100% reliable execution,
/// testing, and preview across all devices, simulators, and web environments.
class SimulatedCameraService implements CameraService {
  final ValueNotifier<CameraState> _stateNotifier =
      ValueNotifier(const CameraState());
  Timer? _recordingTimer;
  DateTime? _recordingStartTime;

  @override
  ValueListenable<CameraState> get state => _stateNotifier;

  @override
  CameraState get currentState => _stateNotifier.value;

  @override
  Future<void> initialize({CameraLens initialLens = CameraLens.back}) async {
    _stateNotifier.value = _stateNotifier.value.copyWith(
      isInitialized: true,
      lens: initialLens,
      zoomLevel: 1.0,
      minZoom: 0.5,
      maxZoom: 5.0,
      exposureOffset: 0.0,
    );
  }

  @override
  Future<void> dispose() async {
    _recordingTimer?.cancel();
    _stateNotifier.dispose();
  }

  @override
  Future<MediaAsset> takePicture() async {
    // Return high quality captured image asset
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return MediaAsset(
      id: 'photo_$timestamp',
      type: MediaAssetType.image,
      source: MediaAssetSource.camera,
      url: 'assets/img.jpg',
      thumbnail: 'assets/img.jpg',
      width: 1080,
      height: 1920,
      metadata: {
        'lens': currentState.lens.name,
        'flash': currentState.flashMode.name,
        'zoom': currentState.zoomLevel,
        'timestamp': timestamp,
      },
    );
  }

  @override
  Future<void> startVideoRecording() async {
    if (currentState.isRecording) return;

    _recordingStartTime = DateTime.now();
    _stateNotifier.value = _stateNotifier.value.copyWith(
      isRecording: true,
      recordingDuration: Duration.zero,
    );

    _recordingTimer?.cancel();
    _recordingTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (_recordingStartTime != null) {
        final elapsed = DateTime.now().difference(_recordingStartTime!);
        _stateNotifier.value = _stateNotifier.value.copyWith(
          recordingDuration: elapsed,
        );
      }
    });
  }

  @override
  Future<MediaAsset> stopVideoRecording() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;

    final duration = currentState.recordingDuration;
    _stateNotifier.value = _stateNotifier.value.copyWith(
      isRecording: false,
      recordingDuration: Duration.zero,
    );

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return MediaAsset(
      id: 'video_$timestamp',
      type: MediaAssetType.video,
      source: MediaAssetSource.camera,
      url: 'assets/sample_video.mp4',
      duration: duration.inMilliseconds > 500 ? duration : const Duration(seconds: 5),
      width: 1080,
      height: 1920,
      metadata: {
        'lens': currentState.lens.name,
        'durationMs': duration.inMilliseconds,
        'timestamp': timestamp,
      },
    );
  }

  @override
  Future<void> switchCamera() async {
    final nextLens = currentState.lens == CameraLens.back
        ? CameraLens.front
        : CameraLens.back;
    _stateNotifier.value = _stateNotifier.value.copyWith(
      lens: nextLens,
      zoomLevel: 1.0, // Reset zoom on camera switch
    );
  }

  @override
  Future<void> setFlashMode(CameraFlash mode) async {
    _stateNotifier.value = _stateNotifier.value.copyWith(flashMode: mode);
  }

  @override
  Future<void> toggleFlash() async {
    final nextFlash = switch (currentState.flashMode) {
      CameraFlash.off => CameraFlash.on,
      CameraFlash.on => CameraFlash.auto,
      CameraFlash.auto => CameraFlash.torch,
      CameraFlash.torch => CameraFlash.off,
    };
    _stateNotifier.value = _stateNotifier.value.copyWith(flashMode: nextFlash);
  }

  @override
  Future<void> setZoom(double zoom) async {
    final clamped = zoom.clamp(currentState.minZoom, currentState.maxZoom);
    _stateNotifier.value = _stateNotifier.value.copyWith(zoomLevel: clamped);
  }

  @override
  Future<void> setExposure(double offset) async {
    final clamped = offset.clamp(-2.0, 2.0);
    _stateNotifier.value = _stateNotifier.value.copyWith(exposureOffset: clamped);
  }

  @override
  Future<void> setFocusPoint(double x, double y) async {
    // Handled by UI reticle animation
  }

  @override
  void toggleGrid() {
    _stateNotifier.value = _stateNotifier.value.copyWith(
      isGridEnabled: !currentState.isGridEnabled,
    );
  }

  @override
  void setTimer(int seconds) {
    _stateNotifier.value = _stateNotifier.value.copyWith(
      timerSeconds: seconds,
    );
  }

  @override
  Widget? buildPreview(BuildContext context) => null;
}
