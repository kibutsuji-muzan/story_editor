import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../media/media_asset.dart';

/// Camera lens direction.
enum CameraLens {
  back,
  front,
}

/// Flash modes.
enum CameraFlash {
  off,
  on,
  auto,
  torch,
}

/// Complete camera state representation.
class CameraState {
  final bool isInitialized;
  final bool isRecording;
  final Duration recordingDuration;
  final CameraFlash flashMode;
  final CameraLens lens;
  final double zoomLevel;
  final double minZoom;
  final double maxZoom;
  final double exposureOffset;
  final bool isGridEnabled;
  final int timerSeconds;
  final String? error;

  const CameraState({
    this.isInitialized = false,
    this.isRecording = false,
    this.recordingDuration = Duration.zero,
    this.flashMode = CameraFlash.off,
    this.lens = CameraLens.back,
    this.zoomLevel = 1.0,
    this.minZoom = 1.0,
    this.maxZoom = 5.0,
    this.exposureOffset = 0.0,
    this.isGridEnabled = false,
    this.timerSeconds = 0,
    this.error,
  });

  CameraState copyWith({
    bool? isInitialized,
    bool? isRecording,
    Duration? recordingDuration,
    CameraFlash? flashMode,
    CameraLens? lens,
    double? zoomLevel,
    double? minZoom,
    double? maxZoom,
    double? exposureOffset,
    bool? isGridEnabled,
    int? timerSeconds,
    String? error,
  }) {
    return CameraState(
      isInitialized: isInitialized ?? this.isInitialized,
      isRecording: isRecording ?? this.isRecording,
      recordingDuration: recordingDuration ?? this.recordingDuration,
      flashMode: flashMode ?? this.flashMode,
      lens: lens ?? this.lens,
      zoomLevel: zoomLevel ?? this.zoomLevel,
      minZoom: minZoom ?? this.minZoom,
      maxZoom: maxZoom ?? this.maxZoom,
      exposureOffset: exposureOffset ?? this.exposureOffset,
      isGridEnabled: isGridEnabled ?? this.isGridEnabled,
      timerSeconds: timerSeconds ?? this.timerSeconds,
      error: error ?? this.error,
    );
  }
}

/// Abstract Camera Service interface for decoupling camera logic from UI.
abstract class CameraService {
  ValueListenable<CameraState> get state;
  CameraState get currentState;

  Future<void> initialize({CameraLens initialLens = CameraLens.back});
  Future<void> dispose();

  Future<MediaAsset> takePicture();
  Future<void> startVideoRecording();
  Future<MediaAsset> stopVideoRecording();

  Future<void> switchCamera();
  Future<void> setFlashMode(CameraFlash mode);
  Future<void> toggleFlash();
  Future<void> setZoom(double zoom);
  Future<void> setExposure(double offset);
  Future<void> setFocusPoint(double x, double y);
  void toggleGrid();
  void setTimer(int seconds);

  /// Optional live hardware preview widget (returns null for simulated/headless services).
  Widget? buildPreview(BuildContext context) => null;
}
