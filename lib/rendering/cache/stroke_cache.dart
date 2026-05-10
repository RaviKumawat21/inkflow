import 'dart:ui' as ui;

import '../models/stroke.dart';
import '../models/stroke_style.dart';
import '../models/canvas_viewport.dart';

/// Manages a cached [ui.Picture] of completed strokes.
///
/// Strategy: All completed strokes are rendered once into a Picture
/// using PictureRecorder. This cached picture is replayed every frame
/// instead of re-executing all draw commands. Only the active stroke
/// is painted fresh each frame on a separate overlay.
///
/// Cache invalidation triggers:
/// - New stroke completed (endStroke)
/// - Stroke erased
/// - Undo/redo
/// - Zoom level change beyond threshold
///
/// This is THE critical optimization that makes the app feel fast.
/// Without it, 500+ strokes would cause frame drops on every repaint.
class StrokeCache {
  /// The cached picture of all completed strokes.
  ui.Picture? _cachedPicture;

  /// Zoom level when cache was last built.
  double? _cachedScale;

  /// Number of strokes when cache was last built.
  int _cachedStrokeCount = 0;

  /// Zoom change threshold before cache is invalidated.
  /// Small zoom changes reuse the cached picture with scaling.
  final double zoomInvalidationThreshold;

  StrokeCache({this.zoomInvalidationThreshold = 0.3});

  /// Get the cached picture, rebuilding if necessary.
  ///
  /// [strokes] - All completed strokes to render.
  /// [viewport] - Current viewport state.
  /// [forceRebuild] - Force cache rebuild regardless of state.
  ///
  /// Returns the cached [ui.Picture] for efficient rendering.
  ui.Picture getCachedPicture({
    required List<Stroke> strokes,
    required CanvasViewport viewport,
    bool forceRebuild = false,
  }) {
    if (!forceRebuild && _isCacheValid(strokes, viewport)) {
      return _cachedPicture!;
    }

    _rebuildCache(strokes, viewport);
    return _cachedPicture!;
  }

  /// Check if the current cache is still valid.
  bool _isCacheValid(List<Stroke> strokes, CanvasViewport viewport) {
    if (_cachedPicture == null) return false;
    if (_cachedStrokeCount != strokes.length) return false;

    // Check if zoom changed significantly
    if (_cachedScale != null) {
      final scaleRatio = viewport.scale / _cachedScale!;
      if ((scaleRatio - 1.0).abs() > zoomInvalidationThreshold) {
        return false;
      }
    }

    return true;
  }

  /// Rebuild the cached picture from all completed strokes.
  void _rebuildCache(List<Stroke> strokes, CanvasViewport viewport) {
    // Dispose old picture
    _cachedPicture?.dispose();

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);

    // Draw all completed strokes
    for (final stroke in strokes) {
      _drawStroke(canvas, stroke);
    }

    _cachedPicture = recorder.endRecording();
    _cachedScale = viewport.scale;
    _cachedStrokeCount = strokes.length;
  }

  /// Draw a single stroke onto a canvas.
  void _drawStroke(ui.Canvas canvas, Stroke stroke) {
    if (stroke.isEmpty) return;
    if (stroke.style.tool == StrokeTool.eraser) return;

    final path = stroke.path;

    if (stroke.style.pressureSensitive && stroke.rawPoints.length > 1) {
      // Pressure-sensitive rendering: draw segments with varying width
      _drawPressureSensitiveStroke(canvas, stroke);
    } else {
      // Constant-width rendering: single drawPath call
      final paint = stroke.style.toPaint();
      canvas.drawPath(path, paint);
    }
  }

  /// Draw a stroke with varying width based on pressure data.
  ///
  /// Instead of a single path, we draw individual segments with
  /// different widths. Uses round caps to blend segments smoothly.
  void _drawPressureSensitiveStroke(ui.Canvas canvas, Stroke stroke) {
    final points = stroke.rawPoints;
    if (points.length < 2) return;

    final basePaint = stroke.style.toPaint();

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];

      // Average pressure between consecutive points
      final avgPressure = (p1.pressure + p2.pressure) / 2;
      final width = stroke.style.widthForPressure(avgPressure);

      basePaint.strokeWidth = width;

      canvas.drawLine(
        p1.toOffset(),
        p2.toOffset(),
        basePaint,
      );
    }
  }

  /// Force invalidation of the cache.
  void invalidate() {
    _cachedPicture?.dispose();
    _cachedPicture = null;
    _cachedStrokeCount = 0;
    _cachedScale = null;
  }

  /// Whether a valid cache exists.
  bool get hasCache => _cachedPicture != null;

  /// Dispose all resources.
  void dispose() {
    _cachedPicture?.dispose();
    _cachedPicture = null;
  }
}
