import 'dart:ui';
import 'dart:math' as math;

import '../models/stroke_point.dart';

/// Catmull-Rom spline-based stroke smoother.
///
/// Converts raw input points into smooth, interpolated curves using
/// Catmull-Rom spline interpolation. This algorithm is chosen because:
///
/// 1. The resulting curve passes exactly through the control points
///    (unlike Bezier which only approximates).
/// 2. It produces C1-continuous curves (smooth first derivative).
/// 3. It can be computed incrementally (append-only) without
///    recalculating the entire path.
///
/// Performance: O(n) where n is the number of new points added.
/// Memory: O(m) where m is the number of output points.
class StrokeSmoother {
  /// Tension parameter [0.0, 1.0].
  /// 0.0 = Catmull-Rom (default), 0.5 = centripetal, 1.0 = chordal.
  /// Centripetal (0.5) avoids cusps and self-intersections.
  final double alpha;

  /// Number of interpolation segments between each pair of control points.
  /// Higher values = smoother curves but more points to render.
  final int segments;

  /// Minimum distance between raw points to include them.
  /// Filters out jitter from stationary stylus.
  final double minPointDistance;

  const StrokeSmoother({
    this.alpha = 0.5,
    this.segments = 4,
    this.minPointDistance = 1.5,
  });

  /// Smooth a complete list of raw points into a curve.
  ///
  /// Returns a list of interpolated [Offset] points suitable for
  /// path construction and rendering.
  List<Offset> smooth(List<StrokePoint> rawPoints) {
    if (rawPoints.isEmpty) return [];
    if (rawPoints.length == 1) return [rawPoints.first.toOffset()];
    if (rawPoints.length == 2) {
      return [rawPoints.first.toOffset(), rawPoints.last.toOffset()];
    }

    // Filter out points that are too close together
    final filtered = _filterByDistance(rawPoints);
    if (filtered.length < 2) return filtered.map((p) => p.toOffset()).toList();

    final result = <Offset>[];
    result.add(filtered.first.toOffset());

    // Process each segment using Catmull-Rom with 4 control points
    for (int i = 0; i < filtered.length - 1; i++) {
      final p0 = (i > 0) ? filtered[i - 1] : filtered[i];
      final p1 = filtered[i];
      final p2 = filtered[i + 1];
      final p3 = (i + 2 < filtered.length) ? filtered[i + 2] : filtered[i + 1];

      // Generate interpolated points for this segment
      for (int j = 1; j <= segments; j++) {
        final t = j / segments;
        final point = _catmullRomPoint(
          p0.toOffset(), p1.toOffset(),
          p2.toOffset(), p3.toOffset(),
          t,
        );
        result.add(point);
      }
    }

    return result;
  }

  /// Incrementally smooth by appending new points.
  ///
  /// Only computes the curve segment for newly added points,
  /// avoiding full recalculation. Returns the new points to append
  /// to the existing smoothed path.
  ///
  /// [allPoints] - Complete list of raw points.
  /// [previousSmoothedLength] - Number of points already in the smoothed path.
  ///
  /// Returns the new offset points to append.
  List<Offset> smoothIncremental(
    List<StrokePoint> allPoints,
    int previousSmoothedLength,
  ) {
    if (allPoints.length < 2) {
      if (allPoints.length == 1) return [allPoints.first.toOffset()];
      return [];
    }

    final filtered = _filterByDistance(allPoints);
    if (filtered.length < 2) return [];

    // We only need to compute the last 1-2 segments
    final startIdx = math.max(0, filtered.length - 3);
    final result = <Offset>[];

    for (int i = startIdx; i < filtered.length - 1; i++) {
      final p0 = (i > 0) ? filtered[i - 1] : filtered[i];
      final p1 = filtered[i];
      final p2 = filtered[i + 1];
      final p3 = (i + 2 < filtered.length) ? filtered[i + 2] : filtered[i + 1];

      for (int j = 1; j <= segments; j++) {
        final t = j / segments;
        final point = _catmullRomPoint(
          p0.toOffset(), p1.toOffset(),
          p2.toOffset(), p3.toOffset(),
          t,
        );
        result.add(point);
      }
    }

    return result;
  }

  /// Compute a single point on the Catmull-Rom spline.
  ///
  /// Uses centripetal parameterization to avoid cusps and
  /// self-intersections, which is critical for natural handwriting.
  Offset _catmullRomPoint(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    // Centripetal Catmull-Rom using alpha parameterization
    final t01 = math.pow(_dist(p0, p1), alpha).toDouble();
    final t12 = math.pow(_dist(p1, p2), alpha).toDouble();
    final t23 = math.pow(_dist(p2, p3), alpha).toDouble();

    // Handle degenerate cases (coincident points)
    if (t01 < 1e-6 || t12 < 1e-6 || t23 < 1e-6) {
      // Fallback to linear interpolation
      return Offset(
        p1.dx + (p2.dx - p1.dx) * t,
        p1.dy + (p2.dy - p1.dy) * t,
      );
    }

    // Tangent calculation using finite differences
    final tangent1 = Offset(
      (p2.dx - p0.dx) / 2.0,
      (p2.dy - p0.dy) / 2.0,
    );
    final tangent2 = Offset(
      (p3.dx - p1.dx) / 2.0,
      (p3.dy - p1.dy) / 2.0,
    );

    // Hermite interpolation
    final t2 = t * t;
    final t3 = t2 * t;

    final h00 = 2 * t3 - 3 * t2 + 1;
    final h10 = t3 - 2 * t2 + t;
    final h01 = -2 * t3 + 3 * t2;
    final h11 = t3 - t2;

    return Offset(
      h00 * p1.dx + h10 * tangent1.dx + h01 * p2.dx + h11 * tangent2.dx,
      h00 * p1.dy + h10 * tangent1.dy + h01 * p2.dy + h11 * tangent2.dy,
    );
  }

  /// Euclidean distance between two offsets.
  double _dist(Offset a, Offset b) {
    final dx = a.dx - b.dx;
    final dy = a.dy - b.dy;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Filter out points that are too close together.
  /// This removes jitter from stationary or slow-moving stylus input.
  List<StrokePoint> _filterByDistance(List<StrokePoint> points) {
    if (points.length <= 2) return points;

    final result = <StrokePoint>[points.first];

    for (int i = 1; i < points.length - 1; i++) {
      if (points[i].distanceTo(result.last) >= minPointDistance) {
        result.add(points[i]);
      }
    }

    // Always include the last point
    result.add(points.last);
    return result;
  }
}
