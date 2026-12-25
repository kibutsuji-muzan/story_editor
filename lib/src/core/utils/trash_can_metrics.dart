import 'package:flutter/material.dart';
import '../../../extensions/context_extensions.dart';

/// Centralised metrics and helpers for the trash-can delete zone.
///
/// Extracted from the former `LayerFrameMetrics` so that trash-can
/// layout concerns live separately from layer-frame layout concerns.
class TrashCanMetrics {
  const TrashCanMetrics._();

  // -------------------------------------------------------------------
  // Responsive scaling (shared reference)
  // -------------------------------------------------------------------
  static const double _referenceWidth = 375.0;
  static const double _maxScale = 1.4;

  static double _scaleFactor(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return (width / _referenceWidth).clamp(1.0, _maxScale);
  }

  // -------------------------------------------------------------------
  // Base (non-responsive) values
  // -------------------------------------------------------------------
  static const double _baseTrashMargin = 10.0;
  static const double _baseTrashPadding = 6.0;
  static const double _baseTrashBorderWidth = 2.0;
  static const double _baseTrashIconSize = 35.0;
  static const double _baseTrashBorderRadius = 100.0;

  // -------------------------------------------------------------------
  // Public responsive accessors
  // -------------------------------------------------------------------
  static double trashMargin(BuildContext context) =>
      _baseTrashMargin * _scaleFactor(context);
  static double trashPadding(BuildContext context) =>
      _baseTrashPadding * _scaleFactor(context);
  static double trashBorderWidth(BuildContext context) =>
      _baseTrashBorderWidth * _scaleFactor(context);
  static double trashIconSize(BuildContext context) =>
      _baseTrashIconSize * _scaleFactor(context);
  static double trashBorderRadius(BuildContext context) =>
      _baseTrashBorderRadius * _scaleFactor(context);

  // -------------------------------------------------------------------
  // Snap & delete behaviour (non-responsive constants)
  // -------------------------------------------------------------------
  static const double snapOutThreshold = 40.0;
  static const double trashActivationRadius = 40.0;
  static const double magnetScaleReduction = 0.75;

  // -------------------------------------------------------------------
  // Derived layout helpers
  // -------------------------------------------------------------------
  static double trashCenterDistanceFromBottom(BuildContext context) {
    return trashMargin(context) +
        trashBorderWidth(context) +
        trashPadding(context) +
        trashIconSize(context) / 2;
  }

  static Size viewportSizeFor(
    BuildContext context, {
    BoxConstraints? constraints,
  }) {
    final mediaPadding = MediaQuery.paddingOf(context);
    final bottomOffset = trashCenterDistanceFromBottom(context);

    constraints ??= BoxConstraints(
      maxHeight: context.screenHeight - mediaPadding.vertical - bottomOffset,
      maxWidth: context.screenWidth - mediaPadding.horizontal,
    );

    if (constraints.hasBoundedWidth && constraints.hasBoundedHeight) {
      return constraints.biggest;
    }

    final mediaSize = MediaQuery.sizeOf(context);
    return Size(
      mediaSize.width - mediaPadding.horizontal,
      mediaSize.height - mediaPadding.vertical,
    );
  }

  static Offset centerOffsetForViewport(
    BuildContext context,
    Size viewportSize,
  ) {
    final bottomOffset = trashCenterDistanceFromBottom(context);
    // viewportSize.height is already reduced by bottomOffset (in
    // viewportSizeFor), so reconstruct the full safe-area height to avoid
    // double-subtracting.
    final safeAreaHeight = viewportSize.height + bottomOffset;
    return Offset(0, safeAreaHeight / 2 - 2 * bottomOffset);
  }

  /// Convenience: computes the trash center for the given context.
  static Offset trashCenterFor(
    BuildContext context, {
    BoxConstraints? constraints,
  }) {
    final viewportSize = viewportSizeFor(context, constraints: constraints);
    return centerOffsetForViewport(context, viewportSize);
  }

  static double distanceToCenter(Offset layerOffset, Offset trashCenter) =>
      (layerOffset - trashCenter).distance;

  static double magnetStrength(double distance) {
    if (distance >= trashActivationRadius) return 0.0;
    final linear = 1.0 - distance / trashActivationRadius;
    return Curves.easeOutCubic.transform(linear.clamp(0.0, 1.0));
  }
}
