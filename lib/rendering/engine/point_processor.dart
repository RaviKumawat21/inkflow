import '../models/stroke_point.dart';
import '../models/stroke_style.dart';

/// Processes raw pointer input into normalized stroke data.
///
/// Handles:
/// - Pressure normalization across different devices
/// - Dynamic stroke width calculation from pressure
/// - Tilt-based width modulation for calligraphy effects
/// - Velocity-based smoothing for natural ink feel
class PointProcessor {
  /// Moving average window size for pressure smoothing.
  /// Prevents sudden width jumps from noisy pressure sensors.
  final int pressureSmoothingWindow;

  /// Moving average window size for position smoothing.
  final int positionSmoothingWindow;

  /// Recent pressure values for moving average.
  final List<double> _pressureHistory = [];

  /// Recent positions for moving average.
  final List<StrokePoint> _positionHistory = [];

  PointProcessor({
    this.pressureSmoothingWindow = 5,
    this.positionSmoothingWindow = 3,
  });

  /// Reset state for a new stroke.
  void reset() {
    _pressureHistory.clear();
    _positionHistory.clear();
  }

  /// Process a raw input point, returning a normalized point.
  ///
  /// Applies pressure smoothing and optional position smoothing
  /// to produce a clean, stable input point.
  StrokePoint processPoint(StrokePoint rawPoint) {
    // Smooth pressure using moving average
    _pressureHistory.add(rawPoint.pressure);
    if (_pressureHistory.length > pressureSmoothingWindow) {
      _pressureHistory.removeAt(0);
    }
    final smoothedPressure = _averagePressure();

    // Smooth position using moving average (reduces high-frequency jitter)
    _positionHistory.add(rawPoint);
    if (_positionHistory.length > positionSmoothingWindow) {
      _positionHistory.removeAt(0);
    }
    final smoothedPosition = _averagePosition();

    return StrokePoint(
      x: smoothedPosition.x,
      y: smoothedPosition.y,
      pressure: smoothedPressure,
      tilt: rawPoint.tilt,
      timestamp: rawPoint.timestamp,
    );
  }

  /// Calculate the dynamic stroke width for a point given a style.
  ///
  /// Combines pressure and tilt to produce the final rendered width.
  double calculateWidth(StrokePoint point, StrokeStyle style) {
    double width = style.baseWidth;

    if (style.pressureSensitive) {
      width = style.widthForPressure(point.pressure);
    }

    if (style.tiltSensitive && point.tilt > 0) {
      // Tilted stylus = wider stroke (like a calligraphy pen)
      final tiltFactor = 1.0 + (point.tilt / 1.5708) * 1.5; // up to 2.5x wider
      width *= tiltFactor;
    }

    return width;
  }

  /// Calculate velocity between two points for velocity-based effects.
  ///
  /// Returns a normalized velocity value [0.0, 1.0] where:
  /// 0.0 = very slow movement
  /// 1.0 = very fast movement
  double calculateNormalizedVelocity(StrokePoint current, StrokePoint previous) {
    final velocity = current.velocityFrom(previous);

    // Normalize: typical stylus speed range is 0 to ~2 px/microsecond
    // Map to [0, 1] with a sigmoid-like curve
    const maxVelocity = 2.0; // pixels per microsecond
    return (velocity / maxVelocity).clamp(0.0, 1.0);
  }

  double _averagePressure() {
    if (_pressureHistory.isEmpty) return 1.0;
    double sum = 0;
    for (final p in _pressureHistory) {
      sum += p;
    }
    return sum / _pressureHistory.length;
  }

  StrokePoint _averagePosition() {
    if (_positionHistory.isEmpty) {
      return StrokePoint(x: 0, y: 0, timestamp: 0);
    }
    if (_positionHistory.length == 1) return _positionHistory.first;

    double sumX = 0, sumY = 0;
    for (final p in _positionHistory) {
      sumX += p.x;
      sumY += p.y;
    }
    final count = _positionHistory.length;

    // Use timestamp and pressure from the latest point
    final latest = _positionHistory.last;
    return StrokePoint(
      x: sumX / count,
      y: sumY / count,
      pressure: latest.pressure,
      tilt: latest.tilt,
      timestamp: latest.timestamp,
    );
  }
}
