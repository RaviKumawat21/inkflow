import 'dart:ui';

import '../models/stroke.dart';
import '../models/canvas_viewport.dart';
import 'quad_tree.dart';

/// Queries the QuadTree to return only strokes visible in the current viewport.
///
/// This is the bridge between the spatial index and the rendering pipeline.
/// By only rendering visible strokes, we maintain high FPS even with
/// thousands of strokes on the canvas.
class ViewportCuller {
  /// Padding factor applied to viewport rect for queries.
  /// Slightly larger than visible area to pre-fetch strokes
  /// near the edges (reduces pop-in during fast panning).
  final double paddingFactor;

  const ViewportCuller({this.paddingFactor = 1.2});

  /// Get all strokes visible in the given viewport.
  ///
  /// [quadTree] - The spatial index containing all strokes.
  /// [viewport] - Current viewport state.
  ///
  /// Returns strokes sorted by creation time for correct z-ordering.
  List<Stroke> getVisibleStrokes(
    QuadTree<Stroke> quadTree,
    CanvasViewport viewport,
  ) {
    // Expand the query rect slightly for prefetching
    final visibleRect = viewport.visibleRect;
    final paddedRect = _expandRect(visibleRect, paddingFactor);

    final strokes = quadTree.query(paddedRect);

    // Sort by creation time to maintain z-order
    strokes.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    return strokes;
  }

  /// Check if a single stroke is visible in the viewport.
  bool isStrokeVisible(Stroke stroke, CanvasViewport viewport) {
    return viewport.visibleRect.overlaps(stroke.boundingBox);
  }

  Rect _expandRect(Rect rect, double factor) {
    final expandX = rect.width * (factor - 1) / 2;
    final expandY = rect.height * (factor - 1) / 2;
    return Rect.fromLTRB(
      rect.left - expandX,
      rect.top - expandY,
      rect.right + expandX,
      rect.bottom + expandY,
    );
  }
}
