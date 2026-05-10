import 'package:flutter/material.dart';


import '../models/canvas_viewport.dart';
import '../cache/stroke_cache.dart';
import '../engine/stroke_engine.dart';

/// Main CustomPainter that renders completed strokes from cache.
///
/// This painter is optimized for performance:
/// 1. Uses [StrokeCache] to replay a pre-recorded Picture instead
///    of re-executing draw commands for every completed stroke.
/// 2. Only repaints when the cache is invalidated (new stroke,
///    erase, undo, or significant zoom change).
/// 3. The active stroke is rendered by a SEPARATE painter
///    ([ActiveStrokePainter]) on its own layer to avoid
///    invalidating this cache during drawing.
///
/// This two-layer approach means completed strokes are never
/// re-rendered during active drawing — the key to low latency.
class CanvasPainter extends CustomPainter {
  final StrokeEngine engine;
  final CanvasViewport viewport;
  final StrokeCache cache;

  CanvasPainter({
    required this.engine,
    required this.viewport,
    required this.cache,
  }) : super(repaint: engine);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    // Apply viewport transform
    canvas.scale(viewport.scale);
    canvas.translate(viewport.offset.dx, viewport.offset.dy);

    // Get visible strokes from spatial index
    final visibleStrokes = engine.getVisibleStrokes(viewport.visibleRect);

    // Draw cached picture of completed strokes
    if (visibleStrokes.isNotEmpty) {
      final picture = cache.getCachedPicture(
        strokes: visibleStrokes,
        viewport: viewport,
        forceRebuild: engine.isCacheInvalid,
      );

      canvas.drawPicture(picture);

      if (engine.isCacheInvalid) {
        engine.markCacheClean();
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(CanvasPainter oldDelegate) {
    return engine.isCacheInvalid ||
        viewport != oldDelegate.viewport ||
        engine.strokeCount != oldDelegate.engine.strokeCount;
  }
}
