// Background painter for page templates
import 'package:flutter/material.dart';

/// Page background types.
enum PageBackground { blank, ruled, grid, dotted }

/// Paints the page background (grid, ruled lines, dots, or blank).
///
/// Cached separately from strokes — only repaints on zoom change
/// or background type change. Wrapped in its own RepaintBoundary.
class BackgroundPainter extends CustomPainter {
  final PageBackground background;
  final Color lineColor;
  final double spacing;
  final double scale;

  BackgroundPainter({
    this.background = PageBackground.blank,
    Color? lineColor,
    this.spacing = 30.0,
    this.scale = 1.0,
  }) : lineColor = lineColor ?? Colors.grey.withValues(alpha: 0.15);

  @override
  void paint(Canvas canvas, Size size) {
    switch (background) {
      case PageBackground.blank:
        break;
      case PageBackground.ruled:
        _paintRuled(canvas, size);
        break;
      case PageBackground.grid:
        _paintGrid(canvas, size);
        break;
      case PageBackground.dotted:
        _paintDotted(canvas, size);
        break;
    }
  }

  void _paintRuled(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.5 / scale
      ..style = PaintingStyle.stroke;

    final scaledSpacing = spacing / scale;
    final startY = 0.0;
    final endY = size.height / scale;

    for (double y = startY; y <= endY; y += scaledSpacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width / scale, y), paint);
    }
  }

  void _paintGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.5 / scale
      ..style = PaintingStyle.stroke;

    final scaledSpacing = spacing / scale;
    final w = size.width / scale;
    final h = size.height / scale;

    // Horizontal lines
    for (double y = 0; y <= h; y += scaledSpacing) {
      canvas.drawLine(Offset(0, y), Offset(w, y), paint);
    }

    // Vertical lines
    for (double x = 0; x <= w; x += scaledSpacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), paint);
    }
  }

  void _paintDotted(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.fill;

    final scaledSpacing = spacing / scale;
    final dotRadius = 1.5 / scale;
    final w = size.width / scale;
    final h = size.height / scale;

    for (double y = 0; y <= h; y += scaledSpacing) {
      for (double x = 0; x <= w; x += scaledSpacing) {
        canvas.drawCircle(Offset(x, y), dotRadius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(BackgroundPainter oldDelegate) {
    return background != oldDelegate.background ||
        lineColor != oldDelegate.lineColor ||
        spacing != oldDelegate.spacing ||
        scale != oldDelegate.scale;
  }
}
