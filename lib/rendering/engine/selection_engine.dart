import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../models/selection.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';

/// Engine for lasso selection, movement, and transformation of strokes.
///
/// Manages the lasso drawing path, hit-testing against strokes,
/// and applying transforms (move, scale) to selected stroke groups.
class SelectionEngine extends ChangeNotifier {
  /// Points of the lasso path being drawn.
  final List<Offset> _lassoPoints = [];
  List<Offset> get lassoPoints => List.unmodifiable(_lassoPoints);

  /// Whether the user is currently drawing a lasso.
  bool _isDrawingLasso = false;
  bool get isDrawingLasso => _isDrawingLasso;

  /// Current selection (null if nothing selected).
  Selection? _selection;
  Selection? get selection => _selection;

  /// Which handle is being dragged (null if not dragging).
  SelectionHandle? _activeHandle;
  SelectionHandle? get activeHandle => _activeHandle;

  /// Starting point of a drag operation.
  Offset? _dragStart;

  // ─── Lasso Drawing ─────────────────────────────────────────

  /// Begin drawing a lasso selection path.
  void beginLasso(Offset point) {
    _clearSelection();
    _lassoPoints.clear();
    _lassoPoints.add(point);
    _isDrawingLasso = true;
    notifyListeners();
  }

  /// Add a point to the lasso path.
  void updateLasso(Offset point) {
    if (!_isDrawingLasso) return;
    _lassoPoints.add(point);
    notifyListeners();
  }

  /// Finish the lasso and select strokes within it.
  void endLasso(List<Stroke> allStrokes) {
    if (!_isDrawingLasso || _lassoPoints.length < 3) {
      _lassoPoints.clear();
      _isDrawingLasso = false;
      notifyListeners();
      return;
    }

    // Build the lasso path
    final lassoPath = Path();
    lassoPath.moveTo(_lassoPoints.first.dx, _lassoPoints.first.dy);
    for (int i = 1; i < _lassoPoints.length; i++) {
      lassoPath.lineTo(_lassoPoints[i].dx, _lassoPoints[i].dy);
    }
    lassoPath.close();

    // Find strokes whose center point is inside the lasso
    final selectedStrokes = <Stroke>[];
    for (final stroke in allStrokes) {
      if (stroke.isEmpty) continue;

      final center = stroke.boundingBox.center;
      if (_isPointInPath(lassoPath, center)) {
        selectedStrokes.add(stroke);
      }
    }

    _lassoPoints.clear();
    _isDrawingLasso = false;

    if (selectedStrokes.isNotEmpty) {
      // Calculate combined bounding box
      Rect combinedBounds = selectedStrokes.first.boundingBox;
      for (int i = 1; i < selectedStrokes.length; i++) {
        combinedBounds = combinedBounds.expandToInclude(
          selectedStrokes[i].boundingBox,
        );
      }

      _selection = Selection(
        strokes: selectedStrokes,
        bounds: combinedBounds,
      );
    }

    notifyListeners();
  }

  // ─── Selection Manipulation ────────────────────────────────

  /// Begin dragging the selection or a handle.
  void beginDrag(Offset point) {
    if (_selection == null) return;

    _activeHandle = _hitTestHandle(point);
    _dragStart = point;
    notifyListeners();
  }

  /// Update the drag operation.
  void updateDrag(Offset point) {
    if (_selection == null || _dragStart == null || _activeHandle == null) return;

    final delta = point - _dragStart!;

    switch (_activeHandle!) {
      case SelectionHandle.body:
        // Move the selection
        _selection = _selection!.copyWith(
          transform: _selection!.transform.copyWith(
            offset: _selection!.transform.offset + delta,
          ),
        );
        break;

      case SelectionHandle.bottomRight:
        // Scale from top-left corner
        final bounds = _selection!.bounds;
        final newWidth = (bounds.width + delta.dx).clamp(20.0, double.infinity);
        final newHeight = (bounds.height + delta.dy).clamp(20.0, double.infinity);
        _selection = _selection!.copyWith(
          transform: _selection!.transform.copyWith(
            scaleX: newWidth / bounds.width,
            scaleY: newHeight / bounds.height,
          ),
        );
        break;

      case SelectionHandle.topLeft:
      case SelectionHandle.topRight:
      case SelectionHandle.bottomLeft:
        // For now, all corner handles use uniform scaling
        final bounds = _selection!.bounds;
        final avgDelta = (delta.dx + delta.dy) / 2;
        final scale = ((bounds.width + avgDelta) / bounds.width).clamp(0.2, 5.0);
        _selection = _selection!.copyWith(
          transform: _selection!.transform.copyWith(
            scaleX: scale,
            scaleY: scale,
          ),
        );
        break;
    }

    _dragStart = point;
    notifyListeners();
  }

  /// End the drag operation.
  void endDrag() {
    _activeHandle = null;
    _dragStart = null;
    notifyListeners();
  }

  /// Apply the current transform to the actual stroke points.
  /// Returns the modified strokes for the engine to update.
  List<Stroke> applyTransform() {
    if (_selection == null || _selection!.transform.isIdentity) {
      return [];
    }

    final transform = _selection!.transform;
    final bounds = _selection!.bounds;
    final modifiedStrokes = <Stroke>[];

    for (final stroke in _selection!.strokes) {
      final newPoints = stroke.rawPoints.map((p) {
        // Translate point relative to selection bounds
        final relX = p.x - bounds.left;
        final relY = p.y - bounds.top;

        // Apply scale
        final scaledX = relX * transform.scaleX;
        final scaledY = relY * transform.scaleY;

        // Apply offset and translate back
        final newX = scaledX + bounds.left + transform.offset.dx;
        final newY = scaledY + bounds.top + transform.offset.dy;

        return StrokePoint(
          x: newX,
          y: newY,
          pressure: p.pressure,
          tilt: p.tilt,
          timestamp: p.timestamp,
        );
      }).toList();

      // Create a new stroke with transformed points
      final newStroke = Stroke(
        id: stroke.id,
        style: stroke.style,
        rawPoints: newPoints,
        isActive: false,
      );
      newStroke.finalize();

      modifiedStrokes.add(newStroke);
    }

    return modifiedStrokes;
  }

  /// Delete all selected strokes.
  /// Returns the strokes to be removed from the engine.
  List<Stroke> deleteSelection() {
    if (_selection == null) return [];
    final strokes = List<Stroke>.from(_selection!.strokes);
    _clearSelection();
    return strokes;
  }

  /// Clear the current selection.
  void clearSelection() {
    _clearSelection();
    notifyListeners();
  }

  bool get hasSelection => _selection != null && _selection!.isNotEmpty;

  void _clearSelection() {
    _selection = null;
    _activeHandle = null;
    _dragStart = null;
  }

  // ─── Hit Testing ───────────────────────────────────────────

  /// Check if a point hits a selection handle or the selection body.
  SelectionHandle? _hitTestHandle(Offset point) {
    if (_selection == null) return null;

    final bounds = _selection!.transformedBounds;
    const handleSize = 16.0;

    // Check corners
    if ((point - bounds.topLeft).distance < handleSize) {
      return SelectionHandle.topLeft;
    }
    if ((point - bounds.topRight).distance < handleSize) {
      return SelectionHandle.topRight;
    }
    if ((point - bounds.bottomLeft).distance < handleSize) {
      return SelectionHandle.bottomLeft;
    }
    if ((point - bounds.bottomRight).distance < handleSize) {
      return SelectionHandle.bottomRight;
    }

    // Check if inside selection
    if (bounds.contains(point)) {
      return SelectionHandle.body;
    }

    return null;
  }

  /// Point-in-polygon test using ray casting algorithm.
  bool _isPointInPath(Path path, Offset point) {
    // Use Flutter's Path.contains for accurate hit testing
    return path.contains(point);
  }

  @override
  void dispose() {
    _lassoPoints.clear();
    _selection = null;
    super.dispose();
  }
}
