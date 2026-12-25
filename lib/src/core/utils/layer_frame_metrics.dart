import 'package:flutter/material.dart';

/// Centralised metrics and helpers for layer frames.
///
/// This class provides responsive scaling based on device width and
/// consolidates layer-frame visual constants. Trash-can related metrics
/// are in [TrashCanMetrics].
class LayerFrameMetrics {
  const LayerFrameMetrics._();

  // -------------------------------------------------------------------
  // Responsive scaling
  // -------------------------------------------------------------------
  static const double _referenceWidth = 375.0; // design reference
  static const double _maxScale = 1.4; // upper bound for wide screens

  static double _scaleFactor(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return (width / _referenceWidth).clamp(1.0, _maxScale);
  }

  // -------------------------------------------------------------------
  // Base (non-responsive) values
  // -------------------------------------------------------------------
  static const double _baseFramePadding = 12.0;
  static const double _baseFrameBorderWidth = 1.5;
  static const double _baseFrameBorderRadius = 8.0;

  // -------------------------------------------------------------------
  // Public responsive accessors
  // -------------------------------------------------------------------
  static double framePadding(BuildContext context) =>
      _baseFramePadding * _scaleFactor(context);
  static double frameBorderWidth(BuildContext context) =>
      _baseFrameBorderWidth * _scaleFactor(context);
  static double frameBorderRadius(BuildContext context) =>
      _baseFrameBorderRadius * _scaleFactor(context);

  // -------------------------------------------------------------------
  // Snap animation tuning
  // -------------------------------------------------------------------
  static const double snappedScale = 0.3;
  static const double animationLerpFactor = 0.15;
  static const double animationSettleThreshold = 0.5;
  static const Duration scaleAnimationDuration = Duration(milliseconds: 100);
}
