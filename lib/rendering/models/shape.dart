import 'dart:ui';

/// Recognized shape types.
enum ShapeType { circle, rectangle, line, arrow, triangle }

/// A recognized shape from freehand stroke analysis.
class RecognizedShape {
  final ShapeType type;
  final Path fittedPath;
  final double confidence;
  final Rect bounds;

  const RecognizedShape({
    required this.type,
    required this.fittedPath,
    required this.confidence,
    required this.bounds,
  });
}
