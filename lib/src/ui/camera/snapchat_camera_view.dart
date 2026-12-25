import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../camera/camera_controller.dart';
import '../../camera/camera_service.dart';
import '../../media/media_asset.dart';
import '../../media/gallery_service.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import '../slots/ui_slot_system.dart';

enum CameraCaptureMode {
  photo,
  video,
  story,
  handsFree,
}

/// Dark-room camera capture screen matching Penpot board `01 · Camera View`.
class SnapchatCameraView extends StatefulWidget {
  final CameraController controller;
  final VoidCallback? onClose;
  final void Function(MediaAsset asset) onMediaCaptured;
  final VoidCallback? onOpenGallery;
  final GalleryService? galleryService;
  final ValueChanged<String?>? onLensSelected;

  const SnapchatCameraView({
    super.key,
    required this.controller,
    required this.onMediaCaptured,
    this.onClose,
    this.onOpenGallery,
    this.galleryService,
    this.onLensSelected,
  });

  @override
  State<SnapchatCameraView> createState() => _SnapchatCameraViewState();
}

class _SnapchatCameraViewState extends State<SnapchatCameraView>
    with TickerProviderStateMixin {
  CameraCaptureMode _activeMode = CameraCaptureMode.photo;
  double _baseZoom = 1.0;
  bool _isFlashing = false;
  bool _shutterPressed = false;
  late AnimationController _pulseController;
  late AnimationController _flipController;

  @override
  void initState() {
    super.initState();
    widget.controller.initialize();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 1.0,
    );
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _flipController.dispose();
    super.dispose();
  }

  void _onTapCapture() async {
    HapticFeedback.mediumImpact();
    setState(() => _isFlashing = true);
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _isFlashing = false);
    });
    final asset = await widget.controller.takePhoto();
    if (asset != null) {
      widget.onMediaCaptured(asset);
    }
  }

  void _onLongPressStartCapture() {
    HapticFeedback.heavyImpact();
    _pulseController.repeat(reverse: true);
    widget.controller.startRecording();
  }

  void _onLongPressEndCapture() async {
    HapticFeedback.mediumImpact();
    _pulseController.stop();
    final asset = await widget.controller.stopRecording();
    if (asset != null) {
      widget.onMediaCaptured(asset);
    }
  }

  void _onFlipCamera() async {
    HapticFeedback.lightImpact();
    _flipController.forward(from: 0.0);
    await widget.controller.flipCamera();
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;

        return Scaffold(
          backgroundColor: StoryDesignTokens.obsidian,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Atmospheric camera viewfinder
              GestureDetector(
                onTapUp: (details) => widget.controller.setFocus(details.localPosition),
                onScaleStart: (_) => _baseZoom = state.zoomLevel,
                onScaleUpdate: (details) =>
                    widget.controller.setZoom(_baseZoom * details.scale),
                child: _buildCameraViewfinder(state),
              ),

              // 2. Framing brackets + rule-of-thirds grid
              const IgnorePointer(child: _FramingBracketsOverlay()),
              IgnorePointer(
                child: AnimatedOpacity(
                  opacity: state.isGridEnabled ? 1.0 : 0.0,
                  duration: StoryDesignTokens.motionStandard,
                  curve: StoryDesignTokens.curveStandard,
                  child: const _CameraGridOverlay(),
                ),
              ),

              // 3. Top & bottom readability scrims
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 150 + padding.top,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.62),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: 250 + padding.bottom,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.86),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 4. Tap-to-focus reticle with exposure tick bar
              if (widget.controller.showFocusReticle &&
                  widget.controller.focusPoint != null)
                Positioned(
                  left: widget.controller.focusPoint!.dx - 34,
                  top: widget.controller.focusPoint!.dy - 34,
                  child: _FocusReticleWidget(
                    key: ValueKey(widget.controller.focusPoint),
                  ),
                ),

              // 5. Zoom readout badge
              Positioned(
                top: padding.top + 68,
                left: 0,
                right: 0,
                child: Center(
                  child: AnimatedOpacity(
                    opacity: state.zoomLevel > 1.05 ? 1.0 : 0.0,
                    duration: StoryDesignTokens.motionMicro,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: StoryDesignTokens.glass,
                        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                        border: StoryDesignTokens.hairlineBorder(0.16),
                      ),
                      child: Text(
                        '${state.zoomLevel.toStringAsFixed(1)}×',
                        style: StoryDesignTokens.monoStyle(
                          12,
                          color: StoryDesignTokens.azureGlow,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 6. Flash blink animation
              IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _isFlashing ? 0.85 : 0.0,
                  duration: const Duration(milliseconds: 110),
                  child: const ColoredBox(color: Colors.white),
                ),
              ),

              // 7. Top controls bar
              Positioned(
                top: padding.top + 12,
                left: 16,
                right: 16,
                child: _buildTopBar(state),
              ),

              // 8. Bottom zoom presets, shutter row, and mode pills
              Positioned(
                bottom: padding.bottom + 14,
                left: 0,
                right: 0,
                child: _buildBottomSection(state),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCameraViewfinder(CameraState state) {
    final livePreview = widget.controller.service.buildPreview(context);
    final isFront = state.lens == CameraLens.front;
    return AnimatedBuilder(
      animation: _flipController,
      builder: (context, _) {
        final rawAngle = _flipController.value * math.pi;
        // Un-mirror past midpoint so front-camera label and preview never end up flipped backwards.
        final angle = rawAngle > math.pi / 2 ? rawAngle - math.pi : rawAngle;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(angle),
          child: livePreview ??
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isFront
                        ? const [Color(0xFF1A1C24), Color(0xFF2B2F3D), Color(0xFF0E0F14)]
                        : const [Color(0xFF0C171E), Color(0xFF172E36), Color(0xFF26444B), Color(0xFF0A1014)],
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      right: -60,
                      top: 140,
                      child: _BokehGlow(
                        size: 260,
                        color: (isFront ? const Color(0xFF64748B) : const Color(0xFF2B6470))
                            .withValues(alpha: 0.28),
                      ),
                    ),
                    Positioned(
                      left: -80,
                      bottom: 240,
                      child: _BokehGlow(
                        size: 260,
                        color: const Color(0xFFD97736).withValues(alpha: 0.14),
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isFront ? LucideIcons.user : LucideIcons.camera,
                            color: Colors.white.withValues(alpha: 0.14),
                            size: 72,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isFront ? 'FRONT CAMERA' : 'BACK CAMERA',
                            style: StoryDesignTokens.monoStyle(
                              11,
                              color: Colors.white.withValues(alpha: 0.26),
                              weight: FontWeight.w600,
                              letterSpacing: 2.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        );
      },
    );
  }

  Widget _buildTopBar(CameraState state) {
    final flashActive = state.flashMode != CameraFlash.off;
    final flashIcon = switch (state.flashMode) {
      CameraFlash.off => LucideIcons.zapOff,
      CameraFlash.on => LucideIcons.zap,
      CameraFlash.auto => LucideIcons.zap,
      CameraFlash.torch => LucideIcons.sunMedium,
    };

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        GlassCircleButton(
          icon: LucideIcons.x,
          tooltip: 'Close',
          onPressed: widget.onClose ?? () => Navigator.maybePop(context),
        ),
        const UISlotView(slot: 'top-center'),
        ClipRRect(
          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: StoryDesignTokens.glassBlurSigma,
              sigmaY: StoryDesignTokens.glassBlurSigma,
            ),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: StoryDesignTokens.glass,
                borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                border: StoryDesignTokens.hairlineBorder(0.14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RailIcon(
                    icon: flashIcon,
                    tooltip: 'Flash: ${state.flashMode.name}',
                    color: flashActive ? StoryDesignTokens.azureGlow : StoryDesignTokens.inkPrimary,
                    active: false,
                    onTap: widget.controller.toggleFlash,
                  ),
                  const SizedBox(width: 2),
                  _RailIcon(
                    icon: LucideIcons.switchCamera,
                    tooltip: 'Flip Camera',
                    color: StoryDesignTokens.inkPrimary,
                    active: false,
                    onTap: _onFlipCamera,
                  ),
                  const SizedBox(width: 2),
                  _RailIcon(
                    icon: LucideIcons.grid3x3,
                    tooltip: 'Toggle Grid',
                    color: state.isGridEnabled
                        ? StoryDesignTokens.azureGlow
                        : StoryDesignTokens.inkPrimary,
                    active: state.isGridEnabled,
                    onTap: widget.controller.toggleGrid,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomSection(CameraState state) {
    final isRecording = state.isRecording;
    final activeZoom = state.zoomLevel < 0.8
        ? 0.5
        : state.zoomLevel >= 2.2
            ? 3.0
            : 1.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Recording duration badge
        AnimatedSwitcher(
          duration: StoryDesignTokens.motionStandard,
          child: isRecording
              ? Padding(
                  key: const ValueKey('rec_pill'),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, _) {
                      final d = state.recordingDuration;
                      final mins = d.inMinutes.toString().padLeft(2, '0');
                      final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: StoryDesignTokens.danger.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                          boxShadow: [
                            BoxShadow(
                              color: StoryDesignTokens.danger
                                  .withValues(alpha: 0.45 * _pulseController.value),
                              blurRadius: 14,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              '$mins:$secs',
                              style: StoryDesignTokens.monoStyle(
                                12,
                                color: Colors.white,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('rec_empty')),
        ),

        // Zoom preset bar (0.5 · 1× · 3×)
        Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: StoryDesignTokens.glass,
            borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
            border: StoryDesignTokens.hairlineBorder(0.10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _zoomChip('0.5', 0.5, activeZoom == 0.5),
              _zoomChip(
                state.zoomLevel > 1.05 && state.zoomLevel < 2.2
                    ? '${state.zoomLevel.toStringAsFixed(1)}×'
                    : '1×',
                1.0,
                activeZoom == 1.0,
              ),
              _zoomChip('3×', 3.0, activeZoom == 3.0),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Gallery · Shutter · Lenses row
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: widget.onOpenGallery ?? _openGalleryPicker,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 2,
                    ),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF8A4B3D), Color(0xFF27314A)],
                    ),
                  ),
                  child: const Icon(LucideIcons.image,
                      color: StoryDesignTokens.inkPrimary, size: 20),
                ),
              ),
              _buildShutterButton(state),
              GlassCircleButton(
                icon: LucideIcons.aperture,
                tooltip: 'Lenses',
                size: 52,
                iconSize: 22,
                onPressed: _openFiltersDrawer,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Mode selector pills
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildModePill('VIDEO', CameraCaptureMode.video),
            const SizedBox(width: 8),
            _buildModePill('PHOTO', CameraCaptureMode.photo),
            const SizedBox(width: 8),
            _buildModePill('STORY', CameraCaptureMode.story),
          ],
        ),
      ],
    );
  }

  Widget _zoomChip(String label, double target, bool active) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        widget.controller.setZoom(target);
      },
      child: AnimatedContainer(
        duration: StoryDesignTokens.motionMicro,
        curve: StoryDesignTokens.curveStandard,
        constraints: const BoxConstraints(minWidth: 36),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? Colors.white.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: StoryDesignTokens.monoStyle(
            11,
            color: active ? StoryDesignTokens.azureGlow : StoryDesignTokens.inkSecondary,
            weight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildShutterButton(CameraState state) {
    final isRecording = state.isRecording;
    return GestureDetector(
      key: const Key('snapchat_capture_btn'),
      onTapDown: (_) => setState(() => _shutterPressed = true),
      onTapCancel: () => setState(() => _shutterPressed = false),
      onTapUp: (_) {
        setState(() => _shutterPressed = false);
        _onTapCapture();
      },
      onLongPressStart: (_) => _onLongPressStartCapture(),
      onLongPressEnd: (_) => _onLongPressEndCapture(),
      child: AnimatedScale(
        scale: _shutterPressed ? 0.90 : 1.0,
        duration: StoryDesignTokens.motionMicro,
        curve: StoryDesignTokens.curveStandard,
        child: SizedBox(
          width: 92,
          height: 92,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: StoryDesignTokens.motionStandard,
                curve: StoryDesignTokens.curveSpring,
                width: isRecording ? 92 : 84,
                height: isRecording ? 92 : 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isRecording ? StoryDesignTokens.danger : Colors.white,
                    width: isRecording ? 4.5 : 4,
                  ),
                ),
              ),
              AnimatedContainer(
                duration: StoryDesignTokens.motionStandard,
                curve: StoryDesignTokens.curveStandard,
                width: isRecording ? 38 : 64,
                height: isRecording ? 38 : 64,
                decoration: BoxDecoration(
                  color: isRecording ? StoryDesignTokens.danger : Colors.white,
                  borderRadius: BorderRadius.circular(isRecording ? 10 : 999),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModePill(String label, CameraCaptureMode mode) {
    final isSelected = _activeMode == mode;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _activeMode = mode);
      },
      child: AnimatedContainer(
        duration: StoryDesignTokens.motionStandard,
        curve: StoryDesignTokens.curveStandard,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
        ),
        child: Text(
          label,
          style: StoryDesignTokens.uiStyle(
            12,
            color: isSelected ? StoryDesignTokens.azureGlow : StoryDesignTokens.inkMuted,
            weight: isSelected ? FontWeight.w600 : FontWeight.w500,
            letterSpacing: 1.1,
          ),
        ),
      ),
    );
  }

  void _openGalleryPicker() async {
    final gallery = widget.galleryService ?? DefaultGalleryService.instance;
    final mediaList = await gallery.getRecentMedia();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StoryModalSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Recent Media',
                  style: StoryDesignTokens.uiStyle(16, weight: FontWeight.w600),
                ),
                const Spacer(),
                GlassPillButton(
                  label: 'Device Gallery',
                  icon: LucideIcons.folder,
                  primary: true,
                  height: 34,
                  fontSize: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  onPressed: () async {
                    Navigator.pop(sheetCtx);
                    final picked = await gallery.pickMedia();
                    if (picked != null && mounted) {
                      widget.onMediaCaptured(picked);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 124,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: mediaList.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (ctx, index) {
                  final item = mediaList[index];
                  return GestureDetector(
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      widget.onMediaCaptured(item);
                    },
                    child: Container(
                      width: 88,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: item.gradientColors != null
                            ? LinearGradient(
                                colors: item.gradientColors!.map((c) => Color(c)).toList(),
                              )
                            : const LinearGradient(
                                colors: [Color(0xFF27314A), Color(0xFF8A4B3D)],
                              ),
                        border: StoryDesignTokens.hairlineBorder(0.16),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        item.type == MediaAssetType.video
                            ? LucideIcons.video
                            : LucideIcons.image,
                        color: StoryDesignTokens.inkPrimary,
                        size: 26,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openFiltersDrawer() {
    const lenses = [
      ('Natural', LucideIcons.sunMedium, null),
      ('Vintage', LucideIcons.blend, 'valencia'),
      ('Cyber', LucideIcons.zap, 'clarendon'),
      ('Glow', LucideIcons.sparkles, 'juno'),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StoryModalSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Camera Lenses',
              style: StoryDesignTokens.uiStyle(16, weight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final (label, iconData, filterId) in lenses)
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      widget.onLensSelected?.call(filterId);
                      Navigator.pop(sheetCtx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 1),
                          content: Text('Lens set to $label'),
                        ),
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: StoryDesignTokens.graphite,
                            border: StoryDesignTokens.hairlineBorder(0.12),
                          ),
                          child: Icon(iconData, color: StoryDesignTokens.inkPrimary, size: 22),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          style: StoryDesignTokens.uiStyle(
                            11,
                            color: StoryDesignTokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RailIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final bool active;
  final VoidCallback onTap;

  const _RailIcon({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: StoryDesignTokens.motionMicro,
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? StoryDesignTokens.azureGlow.withValues(alpha: 0.18)
                : Colors.transparent,
          ),
          child: Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }
}

class _BokehGlow extends StatelessWidget {
  final double size;
  final Color color;

  const _BokehGlow({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}

/// Animated amber tap-to-focus reticle with exposure tick indicator.
class _FocusReticleWidget extends StatefulWidget {
  const _FocusReticleWidget({super.key});

  @override
  State<_FocusReticleWidget> createState() => _FocusReticleWidgetState();
}

class _FocusReticleWidgetState extends State<_FocusReticleWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: StoryDesignTokens.motionStandard,
  )..forward();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = StoryDesignTokens.curveSpring.transform(_anim.value);
        return Transform.scale(
          scale: 1.32 - 0.32 * t,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: StoryDesignTokens.azureGlow, width: 1.6),
                ),
                child: const Icon(LucideIcons.plus, color: StoryDesignTokens.azureGlow, size: 16),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 10,
                height: 44,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 1.5,
                      height: 42,
                      decoration: BoxDecoration(
                        color: StoryDesignTokens.azureGlow.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: StoryDesignTokens.azureGlow,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FramingBracketsOverlay extends StatelessWidget {
  const _FramingBracketsOverlay();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.infinite, painter: _BracketsPainter());
  }
}

class _BracketsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final rect = Rect.fromLTWH(32, size.height * 0.17, size.width - 64, size.height * 0.62);
    const len = 18.0;
    final p = Path()
      ..moveTo(rect.left, rect.top + len)
      ..lineTo(rect.left, rect.top)
      ..lineTo(rect.left + len, rect.top)
      ..moveTo(rect.right - len, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right, rect.top + len)
      ..moveTo(rect.left, rect.bottom - len)
      ..lineTo(rect.left, rect.bottom)
      ..lineTo(rect.left + len, rect.bottom)
      ..moveTo(rect.right - len, rect.bottom)
      ..lineTo(rect.right, rect.bottom)
      ..lineTo(rect.right, rect.bottom - len);
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CameraGridOverlay extends StatelessWidget {
  const _CameraGridOverlay();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.infinite, painter: _GridPainter());
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(size.width / 3, 0), Offset(size.width / 3, size.height), paint);
    canvas.drawLine(Offset(size.width * 2 / 3, 0), Offset(size.width * 2 / 3, size.height), paint);
    canvas.drawLine(Offset(0, size.height / 3), Offset(size.width, size.height / 3), paint);
    canvas.drawLine(Offset(0, size.height * 2 / 3), Offset(size.width, size.height * 2 / 3), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
