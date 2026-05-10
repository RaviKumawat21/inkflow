import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/selection_engine.dart';
import '../models/canvas_viewport.dart';

/// Paints the selection overlay: lasso path, selection box, and drag handles.
///
/// Separate RepaintBoundary layer to avoid repainting strokes.
class SelectionPainter extends CustomPainter {
  final SelectionEngine selectionEngine;
  final CanvasViewport viewport;

  SelectionPainter({
    required this.selectionEngine,
    required this.viewport,
  }) : super(repaint: selectionEngine);

  @override
  void paint(Canvas canvas, Size size) {
    // Draw lasso path if currently selecting
    if (selectionEngine.isDrawingLasso) {
      _drawLassoPath(canvas);
    }

    // Draw selection box and handles
    if (selectionEngine.hasSelection) {
      _drawSelectionBox(canvas);
    }
  }

  void _drawLassoPath(Canvas canvas) {
    final points = selectionEngine.lassoPoints;
    if (points.length < 2) return;

    final path = Path();
    final firstScreen = viewport.worldToScreen(points.first);
    path.moveTo(firstScreen.dx, firstScreen.dy);

    for (int i = 1; i < points.length; i++) {
      final screen = viewport.worldToScreen(points[i]);
      path.lineTo(screen.dx, screen.dy);
    }

    // Dashed lasso line
    final paint = Paint()
      ..color = const Color(0xFF6C63FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..isAntiAlias = true;

    canvas.drawPath(path, paint);

    // Fill with semi-transparent
    final fillPaint = Paint()
      ..color = const Color(0xFF6C63FF).withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;

    path.close();
    canvas.drawPath(path, fillPaint);
  }

  void _drawSelectionBox(Canvas canvas) {
    final selection = selectionEngine.selection!;
    final bounds = selection.transformedBounds;

    // Transform bounds to screen space
    final topLeft = viewport.worldToScreen(bounds.topLeft);
    final bottomRight = viewport.worldToScreen(bounds.bottomRight);
    final screenBounds = Rect.fromPoints(topLeft, bottomRight);

    // Draw selection rectangle
    final borderPaint = Paint()
      ..color = const Color(0xFF6C63FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Marching ants effect
    _drawMarchingAnts(canvas, screenBounds, borderPaint);

    // Draw fill
    final fillPaint = Paint()
      ..color = const Color(0xFF6C63FF).withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;
    canvas.drawRect(screenBounds, fillPaint);

    // Draw corner handles
    _drawHandle(canvas, screenBounds.topLeft);
    _drawHandle(canvas, screenBounds.topRight);
    _drawHandle(canvas, screenBounds.bottomLeft);
    _drawHandle(canvas, screenBounds.bottomRight);
  }

  void _drawHandle(Canvas canvas, Offset center) {
    const handleSize = 10.0;

    // White fill
    final fillPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // Purple border
    final borderPaint = Paint()
      ..color = const Color(0xFF6C63FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final rect = Rect.fromCenter(
      center: center,
      width: handleSize,
      height: handleSize,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      fillPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      borderPaint,
    );
  }

  void _drawMarchingAnts(Canvas canvas, Rect rect, Paint paint) {
    // Simple dashed border using path effect simulation
    final dashWidth = 6.0;
    final dashGap = 4.0;
    final totalDash = dashWidth + dashGap;

    // Draw dashed lines for each edge
    _drawDashedLine(canvas, rect.topLeft, rect.topRight, paint, dashWidth, totalDash);
    _drawDashedLine(canvas, rect.topRight, rect.bottomRight, paint, dashWidth, totalDash);
    _drawDashedLine(canvas, rect.bottomRight, rect.bottomLeft, paint, dashWidth, totalDash);
    _drawDashedLine(canvas, rect.bottomLeft, rect.topLeft, paint, dashWidth, totalDash);
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint,
      double dashWidth, double totalDash) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final length = math.sqrt(dx * dx + dy * dy);
    final unitX = dx / length;
    final unitY = dy / length;

    double distance = 0;
    bool draw = true;

    while (distance < length) {
      final segLength = draw ? dashWidth : (totalDash - dashWidth);
      final clampedLength = math.min(segLength, length - distance);

      if (draw) {
        canvas.drawLine(
          Offset(start.dx + unitX * distance, start.dy + unitY * distance),
          Offset(
            start.dx + unitX * (distance + clampedLength),
            start.dy + unitY * (distance + clampedLength),
          ),
          paint,
        );
      }

      distance += segLength;
      draw = !draw;
    }
  }

  @override
  bool shouldRepaint(SelectionPainter oldDelegate) => true;
}
