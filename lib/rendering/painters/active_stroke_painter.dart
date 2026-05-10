import 'package:flutter/material.dart';

import '../models/stroke.dart';
import '../models/stroke_style.dart';
import '../models/canvas_viewport.dart';
import '../engine/stroke_engine.dart';

/// Lightweight painter for the currently active (in-progress) stroke.
///
/// This painter exists on a SEPARATE RepaintBoundary layer from
/// the completed strokes painter. It repaints every frame during
/// active drawing but is extremely cheap because it only draws
/// a single stroke — typically 10-100 line segments.
///
/// This separation is the core of the two-layer rendering strategy
/// that achieves low-latency handwriting.
class ActiveStrokePainter extends CustomPainter {
  final StrokeEngine engine;
  final CanvasViewport viewport;

  ActiveStrokePainter({
    required this.engine,
    required this.viewport,
  }) : super(repaint: engine);

  @override
  void paint(Canvas canvas, Size size) {
    final activeStroke = engine.activeStroke;
    if (activeStroke == null || activeStroke.isEmpty) return;

    canvas.save();

    // Apply viewport transform
    canvas.scale(viewport.scale);
    canvas.translate(viewport.offset.dx, viewport.offset.dy);

    // Draw the active stroke
    if (activeStroke.style.tool != StrokeTool.eraser) {
      if (activeStroke.style.pressureSensitive &&
          activeStroke.rawPoints.length > 1) {
        _drawPressureSensitive(canvas, activeStroke);
      } else {
        _drawConstantWidth(canvas, activeStroke);
      }
    } else {
      // Draw eraser cursor indicator
      _drawEraserCursor(canvas, activeStroke);
    }

    canvas.restore();
  }

  void _drawConstantWidth(Canvas canvas, Stroke stroke) {
    final path = stroke.path;
    final paint = stroke.style.toPaint();
    canvas.drawPath(path, paint);
  }

  void _drawPressureSensitive(Canvas canvas, Stroke stroke) {
    final points = stroke.rawPoints;
    final paint = stroke.style.toPaint();

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];

      final avgPressure = (p1.pressure + p2.pressure) / 2;
      paint.strokeWidth = stroke.style.widthForPressure(avgPressure);

      canvas.drawLine(p1.toOffset(), p2.toOffset(), paint);
    }
  }

  void _drawEraserCursor(Canvas canvas, Stroke stroke) {
    if (stroke.rawPoints.isEmpty) return;

    final lastPoint = stroke.rawPoints.last.toOffset();
    final cursorPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(lastPoint, stroke.style.baseWidth / 2, cursorPaint);
  }

  @override
  bool shouldRepaint(ActiveStrokePainter oldDelegate) {
    // Always repaint during active drawing for responsiveness
    return engine.isDrawing || viewport != oldDelegate.viewport;
  }
}
