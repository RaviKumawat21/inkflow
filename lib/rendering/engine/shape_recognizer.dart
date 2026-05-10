import 'dart:math' as math;
import 'dart:ui';

import '../models/shape.dart';
import '../models/stroke.dart';

/// Analyzes freehand strokes and recognizes geometric shapes.
///
/// Uses geometric analysis algorithms:
/// - Circle: radius variance from centroid
/// - Rectangle: corner detection via Douglas-Peucker + perpendicularity
/// - Line: linearity score (R² value)
/// - Triangle: 3-corner detection
class ShapeRecognizer {
  /// Minimum confidence to consider a shape recognized.
  final double confidenceThreshold;

  /// Whether shape recognition is enabled.
  bool enabled;

  ShapeRecognizer({
    this.confidenceThreshold = 0.75,
    this.enabled = true,
  });

  /// Analyze a stroke and return a recognized shape if confident enough.
  RecognizedShape? recognize(Stroke stroke) {
    if (!enabled) return null;
    if (stroke.rawPoints.length < 5) return null;

    final points = stroke.rawPoints.map((p) => Offset(p.x, p.y)).toList();

    // Try each shape type in order of specificity
    final line = _detectLine(points);
    if (line != null && line.confidence >= confidenceThreshold) return line;

    final circle = _detectCircle(points);
    if (circle != null && circle.confidence >= confidenceThreshold) return circle;

    final rect = _detectRectangle(points);
    if (rect != null && rect.confidence >= confidenceThreshold) return rect;

    final triangle = _detectTriangle(points);
    if (triangle != null && triangle.confidence >= confidenceThreshold) return triangle;

    return null;
  }

  // ─── Line Detection ────────────────────────────────────────

  RecognizedShape? _detectLine(List<Offset> points) {
    if (points.length < 3) return null;

    final first = points.first;
    final last = points.last;
    final lineLength = (last - first).distance;

    if (lineLength < 30) return null; // Too short to be a line

    // Calculate total stroke length (sum of segments)
    double totalLength = 0;
    for (int i = 0; i < points.length - 1; i++) {
      totalLength += (points[i + 1] - points[i]).distance;
    }

    // A perfect line has ratio of 1.0 (straight distance == path length)
    final straightness = lineLength / totalLength;

    // Also check perpendicular deviation
    double maxDeviation = 0;
    for (final point in points) {
      final d = _pointToLineDistance(point, first, last);
      if (d > maxDeviation) maxDeviation = d;
    }

    final normalizedDeviation = maxDeviation / lineLength;

    // Combine metrics
    final confidence = straightness * (1.0 - normalizedDeviation.clamp(0, 1));

    if (confidence < 0.85) return null;

    // Build perfect line path
    final path = Path()
      ..moveTo(first.dx, first.dy)
      ..lineTo(last.dx, last.dy);

    return RecognizedShape(
      type: ShapeType.line,
      fittedPath: path,
      confidence: confidence,
      bounds: Rect.fromPoints(first, last),
    );
  }

  // ─── Circle Detection ──────────────────────────────────────

  RecognizedShape? _detectCircle(List<Offset> points) {
    if (points.length < 8) return null;

    // Check if the stroke is closed (start ≈ end)
    final closeness = (points.first - points.last).distance;
    final bounds = _getBounds(points);
    final avgDim = (bounds.width + bounds.height) / 2;

    if (closeness > avgDim * 0.3) return null; // Not closed enough

    // Calculate centroid
    double cx = 0, cy = 0;
    for (final p in points) {
      cx += p.dx;
      cy += p.dy;
    }
    cx /= points.length;
    cy /= points.length;
    final centroid = Offset(cx, cy);

    // Calculate average radius and variance
    final distances = points.map((p) => (p - centroid).distance).toList();
    final avgRadius = distances.reduce((a, b) => a + b) / distances.length;

    double variance = 0;
    for (final d in distances) {
      final diff = d - avgRadius;
      variance += diff * diff;
    }
    variance /= distances.length;

    // Coefficient of variation (lower = more circle-like)
    final cv = math.sqrt(variance) / avgRadius;
    final confidence = (1.0 - cv * 3).clamp(0.0, 1.0);

    if (confidence < 0.6) return null;

    // Also check aspect ratio of bounding box (circles have ~1.0)
    final aspectRatio = bounds.width / bounds.height;
    if (aspectRatio < 0.6 || aspectRatio > 1.67) return null;

    // Build perfect circle path
    final path = Path()
      ..addOval(Rect.fromCircle(center: centroid, radius: avgRadius));

    return RecognizedShape(
      type: ShapeType.circle,
      fittedPath: path,
      confidence: confidence,
      bounds: Rect.fromCircle(center: centroid, radius: avgRadius),
    );
  }

  // ─── Rectangle Detection ───────────────────────────────────

  RecognizedShape? _detectRectangle(List<Offset> points) {
    if (points.length < 8) return null;

    // Check if closed
    final closeness = (points.first - points.last).distance;
    final bounds = _getBounds(points);
    final avgDim = (bounds.width + bounds.height) / 2;

    if (closeness > avgDim * 0.3) return null;

    // Simplify the path to find corners using Douglas-Peucker
    final simplified = _douglasPeucker(points, avgDim * 0.08);

    // A rectangle has 4 corners (+1 for closing = 5 points)
    if (simplified.length < 4 || simplified.length > 6) return null;

    // Remove the closing point if it's close to the first
    final corners = List<Offset>.from(simplified);
    if (corners.length >= 5 && (corners.last - corners.first).distance < avgDim * 0.2) {
      corners.removeLast();
    }

    if (corners.length != 4) return null;

    // Check if angles are approximately 90 degrees
    double angleScore = 0;
    for (int i = 0; i < 4; i++) {
      final prev = corners[(i + 3) % 4];
      final curr = corners[i];
      final next = corners[(i + 1) % 4];

      final angle = _angleBetween(prev, curr, next);
      final deviation = (angle - math.pi / 2).abs();
      angleScore += 1.0 - (deviation / (math.pi / 4)).clamp(0, 1);
    }
    angleScore /= 4;

    if (angleScore < 0.6) return null;

    // Check if edges are straight
    double edgeScore = _computeEdgeStraightness(points, corners);

    final confidence = (angleScore * 0.6 + edgeScore * 0.4).clamp(0.0, 1.0);

    // Build perfect rectangle from fitted bounds
    final rectBounds = _getBounds(corners);
    final path = Path()..addRect(rectBounds);

    return RecognizedShape(
      type: ShapeType.rectangle,
      fittedPath: path,
      confidence: confidence,
      bounds: rectBounds,
    );
  }

  // ─── Triangle Detection ────────────────────────────────────

  RecognizedShape? _detectTriangle(List<Offset> points) {
    if (points.length < 6) return null;

    // Check if closed
    final closeness = (points.first - points.last).distance;
    final bounds = _getBounds(points);
    final avgDim = (bounds.width + bounds.height) / 2;

    if (closeness > avgDim * 0.35) return null;

    final simplified = _douglasPeucker(points, avgDim * 0.1);

    final corners = List<Offset>.from(simplified);
    if (corners.length >= 4 && (corners.last - corners.first).distance < avgDim * 0.25) {
      corners.removeLast();
    }

    if (corners.length != 3) return null;

    // Build perfect triangle
    final path = Path()
      ..moveTo(corners[0].dx, corners[0].dy)
      ..lineTo(corners[1].dx, corners[1].dy)
      ..lineTo(corners[2].dx, corners[2].dy)
      ..close();

    return RecognizedShape(
      type: ShapeType.triangle,
      fittedPath: path,
      confidence: 0.8,
      bounds: _getBounds(corners),
    );
  }

  // ─── Helper Methods ────────────────────────────────────────

  double _pointToLineDistance(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final ap = p - a;
    final lengthSq = ab.dx * ab.dx + ab.dy * ab.dy;

    if (lengthSq == 0) return (p - a).distance;

    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lengthSq).clamp(0.0, 1.0);
    final projection = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
    return (p - projection).distance;
  }

  Rect _getBounds(List<Offset> points) {
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;

    for (final p in points) {
      if (p.dx < minX) minX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy > maxY) maxY = p.dy;
    }

    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  double _angleBetween(Offset a, Offset b, Offset c) {
    final ba = a - b;
    final bc = c - b;

    final dot = ba.dx * bc.dx + ba.dy * bc.dy;
    final cross = ba.dx * bc.dy - ba.dy * bc.dx;

    return cross.abs() > 0 ? (math.atan2(cross.abs(), dot)).abs() : 0;
  }

  double _computeEdgeStraightness(List<Offset> allPoints, List<Offset> corners) {
    if (corners.length < 3) return 0;

    // For each edge, find all points near it and check deviation
    double totalScore = 0;

    for (int i = 0; i < corners.length; i++) {
      final a = corners[i];
      final b = corners[(i + 1) % corners.length];
      final edgeLen = (b - a).distance;

      if (edgeLen < 5) continue;

      int count = 0;
      double totalDeviation = 0;

      for (final p in allPoints) {
        final d = _pointToLineDistance(p, a, b);
        // Only consider points near this edge
        if (d < edgeLen * 0.5) {
          totalDeviation += d;
          count++;
        }
      }

      if (count > 0) {
        final avgDeviation = totalDeviation / count;
        totalScore += (1.0 - (avgDeviation / edgeLen).clamp(0, 1));
      }
    }

    return totalScore / corners.length;
  }

  /// Douglas-Peucker path simplification.
  List<Offset> _douglasPeucker(List<Offset> points, double epsilon) {
    if (points.length <= 2) return points;

    double maxDist = 0;
    int index = 0;

    for (int i = 1; i < points.length - 1; i++) {
      final d = _pointToLineDistance(points[i], points.first, points.last);
      if (d > maxDist) {
        maxDist = d;
        index = i;
      }
    }

    if (maxDist > epsilon) {
      final left = _douglasPeucker(points.sublist(0, index + 1), epsilon);
      final right = _douglasPeucker(points.sublist(index), epsilon);

      return [...left.sublist(0, left.length - 1), ...right];
    } else {
      return [points.first, points.last];
    }
  }
}
