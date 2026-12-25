import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:story_editor/src/core/utils/trash_can_metrics.dart';

/// Pure-logic controller for the trash-can delete interaction.
///
/// Manages the drag-to-delete state that is shared between [LayerFrame]
/// (which produces drag events) and the [TrashCan] widget (which visualises
/// the delete zone). Neither widget needs to know about the other — they
/// both talk through this controller.
class TrashCanController extends ChangeNotifier {
  bool _isDragging = false;
  bool _isOverTrash = false;
  bool _isSnapped = false;

  /// The gesture offset recorded at the moment the layer snapped.
  /// Used to measure cursor travel so we can decide when to "snap out".
  Offset? _snapOriginOffset;

  /// Cached live global bounding rect of the rendered trash target.
  Rect? _targetRect;

  // ── Public getters ──────────────────────────────────────────────────────

  /// Whether a layer is currently being dragged.
  bool get isDragging => _isDragging;

  /// Whether the dragged layer is within the trash activation zone.
  bool get isOverTrash => _isOverTrash;

  /// Whether the dragged layer has snapped to the trash center.
  bool get isSnapped => _isSnapped;

  /// The gesture offset when snapping occurred.
  Offset? get snapOriginOffset => _snapOriginOffset;

  /// Live global bounding rect of the rendered trash delete zone, if mounted.
  Rect? get targetRect => _targetRect;

  /// Updates the cached global delete-zone rect without triggering rebuilds.
  void setTargetRect(Rect? rect) => _targetRect = rect;

  /// Resolves the delete-zone global rect using the measured widget rect when
  /// available, falling back to viewport metrics on the first drag frame.
  Rect resolveDeleteZone(BuildContext context) {
    final cached = _targetRect;
    if (cached != null && !cached.isEmpty) return cached;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final margin = TrashCanMetrics.trashMargin(context);
    final centerY = size.height - pad.bottom - margin - 6 - 60;
    return Rect.fromCenter(
      center: Offset(size.width / 2, centerY),
      width: 120,
      height: 120,
    );
  }

  /// Returns true when [globalPoint] lies inside [zone] or its circular snap ring.
  static bool isPointInDeleteZone(Offset globalPoint, Rect zone) {
    if (zone.contains(globalPoint)) return true;
    final radius = math.max(
      TrashCanMetrics.trashActivationRadius,
      zone.shortestSide / 2,
    );
    return (globalPoint - zone.center).distance <= radius;
  }

  // ── State transitions ──────────────────────────────────────────────────

  /// Call when a drag gesture starts on a layer.
  void startDrag() {
    _isDragging = true;
    _isOverTrash = false;
    _isSnapped = false;
    _snapOriginOffset = null;
    notifyListeners();
  }

  /// Call when the drag gesture ends.
  void endDrag() {
    _isDragging = false;
    _isOverTrash = false;
    _isSnapped = false;
    _snapOriginOffset = null;
    _targetRect = null;
    notifyListeners();
  }

  /// Snaps to the bin when EITHER the dragged widget's center OR the active
  /// drag pointer enters the delete zone.
  bool updateDragPositionWithPointer({
    required Offset layerCenterGlobal,
    required Offset pointerGlobal,
    required BuildContext context,
  }) {
    if (!_isDragging) return false;

    final zone = resolveDeleteZone(context);
    final centerInside = isPointInDeleteZone(layerCenterGlobal, zone);
    final pointerInside = isPointInDeleteZone(pointerGlobal, zone);

    final wasOverTrash = _isOverTrash;
    _isOverTrash = centerInside || pointerInside;

    if (_isOverTrash && !wasOverTrash && !_isSnapped) {
      _isSnapped = true;
      _snapOriginOffset = pointerGlobal;
      notifyListeners();
      return true;
    }

    if (wasOverTrash != _isOverTrash) {
      notifyListeners();
    }

    return false;
  }

  /// Legacy local-offset proximity check kept for existing callers.
  bool updateDragPosition(Offset layerOffset, BuildContext context) {
    if (!_isDragging) return false;

    final trashCenter = TrashCanMetrics.trashCenterFor(context);
    final distance = TrashCanMetrics.distanceToCenter(
      layerOffset,
      trashCenter,
    );

    final wasOverTrash = _isOverTrash;
    _isOverTrash = distance < TrashCanMetrics.trashActivationRadius;

    if (_isOverTrash && !wasOverTrash && !_isSnapped) {
      _isSnapped = true;
      _snapOriginOffset = layerOffset;
      notifyListeners();
      return true;
    }

    if (wasOverTrash != _isOverTrash) {
      notifyListeners();
    }

    return false;
  }

  /// Checks whether the cursor has travelled far enough from the snap origin
  /// to break out of the snapped state. Returns `true` if snap was broken.
  bool checkSnapOut(Offset cursorOffset) {
    if (!_isSnapped || _snapOriginOffset == null) return false;

    // Never unsnap while the user's pointer is still inside the delete zone.
    final zone = _targetRect;
    if (zone != null && !zone.isEmpty && isPointInDeleteZone(cursorOffset, zone)) {
      return false;
    }

    final travel = (cursorOffset - _snapOriginOffset!).distance;
    if (travel > TrashCanMetrics.snapOutThreshold) {
      _isSnapped = false;
      _isOverTrash = false;
      _snapOriginOffset = null;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Resets all snap state without ending the drag.
  void resetSnap() {
    _isSnapped = false;
    _isOverTrash = false;
    _snapOriginOffset = null;
    notifyListeners();
  }
}
