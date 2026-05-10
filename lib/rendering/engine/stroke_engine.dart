import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../models/stroke.dart';
import '../models/stroke_point.dart';
import '../models/stroke_style.dart';
import '../spatial/quad_tree.dart';
import 'point_processor.dart';
import 'shape_recognizer.dart';
import 'stroke_smoother.dart';

/// Core stroke lifecycle manager and rendering state coordinator.
///
/// This is the central engine that manages:
/// - Active stroke drawing (begin → update → end)
/// - Completed stroke storage with QuadTree indexing
/// - Undo/redo history
/// - Cache invalidation signaling
///
/// Extends [ChangeNotifier] so CustomPainters can subscribe
/// to repaint triggers with minimal overhead.
class StrokeEngine extends ChangeNotifier {
  /// All completed (finalized) strokes on the current page.
  final List<Stroke> _completedStrokes = [];
  List<Stroke> get completedStrokes => List.unmodifiable(_completedStrokes);

  /// The stroke currently being drawn (null when idle).
  Stroke? _activeStroke;
  Stroke? get activeStroke => _activeStroke;

  /// Spatial index for efficient viewport culling.
  final QuadTree<Stroke> _quadTree;

  /// Stroke smoother for Catmull-Rom interpolation.
  final StrokeSmoother _smoother;

  /// Point processor for pressure/tilt normalization.
  final PointProcessor _pointProcessor;

  /// Undo history stack.
  final List<_StrokeAction> _undoStack = [];

  /// Redo history stack.
  final List<_StrokeAction> _redoStack = [];

  /// Maximum undo history size.
  final int maxUndoHistory;

  /// Shape recognizer for auto-detecting geometric shapes.
  final ShapeRecognizer _shapeRecognizer;

  /// Whether the cached picture needs rebuilding.
  bool _cacheInvalid = true;
  bool get isCacheInvalid => _cacheInvalid;

  /// Whether we're currently in a drawing gesture.
  bool get isDrawing => _activeStroke != null;

  /// Whether shape recognition is enabled.
  bool get shapeRecognitionEnabled => _shapeRecognizer.enabled;
  set shapeRecognitionEnabled(bool value) => _shapeRecognizer.enabled = value;

  StrokeEngine({
    Rect worldBounds = const Rect.fromLTRB(-50000, -50000, 50000, 50000),
    this.maxUndoHistory = 100,
    StrokeSmoother? smoother,
    PointProcessor? pointProcessor,
    ShapeRecognizer? shapeRecognizer,
  })  : _smoother = smoother ?? const StrokeSmoother(),
        _pointProcessor = pointProcessor ?? PointProcessor(),
        _shapeRecognizer = shapeRecognizer ?? ShapeRecognizer(),
        _quadTree = QuadTree<Stroke>(
          bounds: worldBounds,
          maxDepth: 10,
          maxItems: 10,
        );

  // ─── Drawing Lifecycle ─────────────────────────────────────

  /// Begin a new stroke at the given point with the given style.
  void beginStroke(StrokePoint point, StrokeStyle style, {String pageId = ''}) {
    _pointProcessor.reset();

    final processed = _pointProcessor.processPoint(point);
    _activeStroke = Stroke(
      style: style,
      rawPoints: [processed],
      smoothedPath: [processed.toOffset()],
      pageId: pageId,
    );

    notifyListeners();
  }

  /// Add a point to the active stroke.
  /// This is called on every pointer-move event during drawing.
  void updateStroke(StrokePoint point) {
    if (_activeStroke == null) return;

    final processed = _pointProcessor.processPoint(point);
    _activeStroke!.addPoint(processed);

    // Incremental smoothing: only compute the new segment
    final smoothed = _smoother.smooth(_activeStroke!.rawPoints);
    _activeStroke!.updateSmoothedPath(smoothed);

    notifyListeners();
  }

  /// End the active stroke and move it to completed strokes.
  void endStroke() {
    if (_activeStroke == null) return;

    final stroke = _activeStroke!;
    stroke.finalize();

    // Final full smoothing pass for best quality
    final smoothed = _smoother.smooth(stroke.rawPoints);
    stroke.updateSmoothedPath(smoothed);

    // Try shape recognition (only for pen/marker tools)
    if (stroke.style.tool == StrokeTool.pen ||
        stroke.style.tool == StrokeTool.marker) {
      final shape = _shapeRecognizer.recognize(stroke);
      if (shape != null) {
        // Replace stroke path with fitted shape geometry
        stroke.updateSmoothedPath(_pathToOffsets(shape.fittedPath));
      }
    }

    _completedStrokes.add(stroke);
    _quadTree.insert(stroke, stroke.boundingBox);

    // Record for undo
    _pushUndo(_StrokeAction.add(stroke));

    _activeStroke = null;
    _cacheInvalid = true;

    notifyListeners();
  }

  /// Cancel the active stroke without saving it.
  void cancelStroke() {
    if (_activeStroke == null) return;
    _activeStroke = null;
    notifyListeners();
  }

  // ─── Eraser ────────────────────────────────────────────────

  /// Erase strokes that intersect with the given point.
  /// Returns the number of strokes erased.
  int eraseAt(Offset worldPoint, {double radius = 10.0}) {
    final hitRect = Rect.fromCircle(center: worldPoint, radius: radius);
    final candidates = _quadTree.query(hitRect);

    int erased = 0;
    for (final stroke in candidates) {
      if (stroke.hitTest(worldPoint, tolerance: radius)) {
        _completedStrokes.remove(stroke);
        _quadTree.remove(stroke, stroke.boundingBox);
        _pushUndo(_StrokeAction.remove(stroke));
        erased++;
      }
    }

    if (erased > 0) {
      _cacheInvalid = true;
      notifyListeners();
    }

    return erased;
  }

  // ─── Undo / Redo ───────────────────────────────────────────

  /// Undo the last action.
  bool undo() {
    if (_undoStack.isEmpty) return false;

    final action = _undoStack.removeLast();
    _redoStack.add(action);

    switch (action.type) {
      case _ActionType.add:
        _completedStrokes.remove(action.stroke);
        _quadTree.remove(action.stroke, action.stroke.boundingBox);
        break;
      case _ActionType.remove:
        _completedStrokes.add(action.stroke);
        _quadTree.insert(action.stroke, action.stroke.boundingBox);
        break;
    }

    _cacheInvalid = true;
    notifyListeners();
    return true;
  }

  /// Redo the last undone action.
  bool redo() {
    if (_redoStack.isEmpty) return false;

    final action = _redoStack.removeLast();
    _undoStack.add(action);

    switch (action.type) {
      case _ActionType.add:
        _completedStrokes.add(action.stroke);
        _quadTree.insert(action.stroke, action.stroke.boundingBox);
        break;
      case _ActionType.remove:
        _completedStrokes.remove(action.stroke);
        _quadTree.remove(action.stroke, action.stroke.boundingBox);
        break;
    }

    _cacheInvalid = true;
    notifyListeners();
    return true;
  }

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  // ─── Viewport Queries ──────────────────────────────────────

  /// Get all strokes visible in the given viewport rectangle.
  /// Uses QuadTree for O(log N) spatial lookup.
  List<Stroke> getVisibleStrokes(Rect viewportRect) {
    return _quadTree.query(viewportRect);
  }

  /// Mark the cache as valid (called after cache rebuild).
  void markCacheClean() {
    _cacheInvalid = false;
  }

  // ─── State Management ─────────────────────────────────────

  /// Total number of completed strokes.
  int get strokeCount => _completedStrokes.length;

  /// Clear all strokes from the canvas.
  void clearAll() {
    // Push bulk undo
    for (final stroke in _completedStrokes) {
      _pushUndo(_StrokeAction.remove(stroke));
    }

    _completedStrokes.clear();
    _quadTree.clear();
    _activeStroke = null;
    _cacheInvalid = true;
    notifyListeners();
  }

  /// Load strokes from storage (e.g., when opening a page).
  void loadStrokes(List<Stroke> strokes) {
    _completedStrokes.clear();
    _quadTree.clear();
    _undoStack.clear();
    _redoStack.clear();

    for (final stroke in strokes) {
      _completedStrokes.add(stroke);
      _quadTree.insert(stroke, stroke.boundingBox);
    }

    _cacheInvalid = true;
    notifyListeners();
  }

  // ─── Private Helpers ───────────────────────────────────────

  void _pushUndo(_StrokeAction action) {
    _undoStack.add(action);
    if (_undoStack.length > maxUndoHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear(); // New action invalidates redo history
  }

  /// Convert a Path to a list of Offsets by sampling its metrics.
  List<Offset> _pathToOffsets(Path path) {
    final metrics = path.computeMetrics();
    final offsets = <Offset>[];

    for (final metric in metrics) {
      final length = metric.length;
      // Sample every 2 pixels along the path
      final step = 2.0;
      for (double d = 0; d <= length; d += step) {
        final tangent = metric.getTangentForOffset(d);
        if (tangent != null) {
          offsets.add(tangent.position);
        }
      }
    }

    return offsets;
  }

  @override
  void dispose() {
    _completedStrokes.clear();
    _quadTree.clear();
    _undoStack.clear();
    _redoStack.clear();
    super.dispose();
  }
}

// ─── Internal Action Types ─────────────────────────────────

enum _ActionType { add, remove }

class _StrokeAction {
  final _ActionType type;
  final Stroke stroke;

  const _StrokeAction._(this.type, this.stroke);

  factory _StrokeAction.add(Stroke stroke) => _StrokeAction._(_ActionType.add, stroke);
  factory _StrokeAction.remove(Stroke stroke) => _StrokeAction._(_ActionType.remove, stroke);
}
