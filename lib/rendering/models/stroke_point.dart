import 'dart:ui';

/// Represents a single point in a stroke with full stylus metadata.
///
/// This is the fundamental building block of the vector stroke system.
/// Each point captures position, pressure, tilt, and timing information
/// for accurate stroke reconstruction and pressure-sensitive rendering.
class StrokePoint {
  /// X coordinate in world space (canvas coordinates).
  final double x;

  /// Y coordinate in world space (canvas coordinates).
  final double y;

  /// Stylus pressure normalized to [0.0, 1.0].
  /// 0.0 = no pressure (hovering), 1.0 = maximum pressure.
  /// Defaults to 1.0 for devices without pressure sensitivity.
  final double pressure;

  /// Stylus tilt angle in radians.
  /// 0.0 = perpendicular to screen, π/2 = flat against screen.
  final double tilt;

  /// Timestamp in microseconds since epoch.
  /// Used for velocity calculation and replay.
  final int timestamp;

  const StrokePoint({
    required this.x,
    required this.y,
    this.pressure = 1.0,
    this.tilt = 0.0,
    required this.timestamp,
  });

  /// Create a StrokePoint from a Flutter [Offset] with optional metadata.
  factory StrokePoint.fromOffset(
    Offset offset, {
    double pressure = 1.0,
    double tilt = 0.0,
    int? timestamp,
  }) {
    return StrokePoint(
      x: offset.dx,
      y: offset.dy,
      pressure: pressure.clamp(0.0, 1.0),
      tilt: tilt.clamp(0.0, 1.5708), // 0 to π/2
      timestamp: timestamp ?? DateTime.now().microsecondsSinceEpoch,
    );
  }

  /// Convert to Flutter [Offset] for rendering.
  Offset toOffset() => Offset(x, y);

  /// Calculate the distance to another point.
  double distanceTo(StrokePoint other) {
    final dx = x - other.x;
    final dy = y - other.y;
    return (dx * dx + dy * dy).sqrt();
  }

  /// Calculate velocity between this point and a previous point.
  /// Returns pixels per microsecond.
  double velocityFrom(StrokePoint previous) {
    final dt = (timestamp - previous.timestamp).abs();
    if (dt == 0) return 0.0;
    return distanceTo(previous) / dt;
  }

  /// Linear interpolation between two points.
  StrokePoint lerpTo(StrokePoint other, double t) {
    return StrokePoint(
      x: x + (other.x - x) * t,
      y: y + (other.y - y) * t,
      pressure: pressure + (other.pressure - pressure) * t,
      tilt: tilt + (other.tilt - tilt) * t,
      timestamp: (timestamp + ((other.timestamp - timestamp) * t)).round(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StrokePoint &&
        other.x == x &&
        other.y == y &&
        other.pressure == pressure &&
        other.tilt == tilt &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode => Object.hash(x, y, pressure, tilt, timestamp);

  @override
  String toString() =>
      'StrokePoint($x, $y, p:${pressure.toStringAsFixed(2)}, t:$timestamp)';
}

/// Extension for sqrt without importing math.
extension on num {
  double sqrt() {
    if (this <= 0) return 0.0;
    // Newton's method for square root
    double x = toDouble();
    double y = x;
    for (int i = 0; i < 20; i++) {
      y = (y + x / y) / 2;
    }
    return y;
  }
}
