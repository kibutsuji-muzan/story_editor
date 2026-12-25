import 'dart:async';
import 'package:flutter/material.dart';
import 'camera_service.dart';
import 'simulated_camera_service.dart';
import '../media/media_asset.dart';
import '../events/event_bus.dart';

/// Controller coordinating camera operations, UI state, and transition to Story Editor.
class CameraController extends ChangeNotifier {
  final CameraService _service;
  final void Function(MediaAsset asset)? onMediaCaptured;

  Offset? _focusPoint;
  bool _showFocusReticle = false;
  Timer? _focusTimer;

  CameraController({
    CameraService? service,
    this.onMediaCaptured,
  }) : _service = service ?? SimulatedCameraService() {
    _service.state.addListener(_onServiceStateChanged);
  }

  CameraService get service => _service;
  CameraState get state => _service.currentState;
  Offset? get focusPoint => _focusPoint;
  bool get showFocusReticle => _showFocusReticle;

  void _onServiceStateChanged() {
    notifyListeners();
  }

  Future<void> initialize({CameraLens initialLens = CameraLens.back}) async {
    await _service.initialize(initialLens: initialLens);
    EventBus.global.emit(
      CameraStateChangedEvent(
        isRecording: state.isRecording,
        isFrontCamera: state.lens == CameraLens.front,
      ),
    );
  }

  Future<MediaAsset?> takePhoto() async {
    if (state.isRecording) return null;
    final asset = await _service.takePicture();
    EventBus.global.emit(
      CameraCapturedEvent(mediaPath: asset.url, mediaType: 'image'),
    );
    onMediaCaptured?.call(asset);
    return asset;
  }

  Future<void> startRecording() async {
    if (state.isRecording) return;
    await _service.startVideoRecording();
    EventBus.global.emit(
      CameraStateChangedEvent(
        isRecording: true,
        isFrontCamera: state.lens == CameraLens.front,
      ),
    );
    notifyListeners();
  }

  Future<MediaAsset?> stopRecording() async {
    if (!state.isRecording) return null;
    final asset = await _service.stopVideoRecording();
    EventBus.global.emit(
      CameraCapturedEvent(mediaPath: asset.url, mediaType: 'video'),
    );
    EventBus.global.emit(
      CameraStateChangedEvent(
        isRecording: false,
        isFrontCamera: state.lens == CameraLens.front,
      ),
    );
    notifyListeners();
    onMediaCaptured?.call(asset);
    return asset;
  }

  Future<void> flipCamera() async {
    await _service.switchCamera();
    EventBus.global.emit(
      CameraStateChangedEvent(
        isRecording: state.isRecording,
        isFrontCamera: state.lens == CameraLens.front,
      ),
    );
    notifyListeners();
  }

  Future<void> toggleFlash() async {
    await _service.toggleFlash();
    notifyListeners();
  }

  Future<void> setZoom(double zoom) async {
    await _service.setZoom(zoom);
    notifyListeners();
  }

  Future<void> setExposure(double exposure) async {
    await _service.setExposure(exposure);
    notifyListeners();
  }

  void setFocus(Offset point) {
    _focusPoint = point;
    _showFocusReticle = true;
    _service.setFocusPoint(point.dx, point.dy);
    notifyListeners();

    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(milliseconds: 1200), () {
      _showFocusReticle = false;
      notifyListeners();
    });
  }

  void toggleGrid() {
    _service.toggleGrid();
    notifyListeners();
  }

  void setTimer(int seconds) {
    _service.setTimer(seconds);
    notifyListeners();
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    _service.state.removeListener(_onServiceStateChanged);
    _service.dispose();
    super.dispose();
  }
}
