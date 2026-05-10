import 'dart:ui';

/// The type of drawing tool being used.
enum StrokeTool {
  /// Standard pen with pressure-sensitive width.
  pen,

  /// Semi-transparent highlighter with flat tip.
  highlighter,

  /// Eraser tool - removes strokes it intersects.
  eraser,

  /// Marker with constant width, no pressure sensitivity.
  marker,

  /// Calligraphy pen with tilt-sensitive width.
  calligraphy,

  /// Lasso selection tool - select, move, resize strokes.
  lasso,

  /// Text tool - place editable text boxes.
  text,
}

/// Visual style configuration for a stroke.
///
/// Immutable value object that defines how a stroke should be rendered.
/// Separated from stroke data to allow style reuse and easy tool switching.
class StrokeStyle {
  /// The drawing tool type.
  final StrokeTool tool;

  /// Stroke color (includes alpha for transparency).
  final Color color;

  /// Base stroke width in logical pixels.
  /// Actual rendered width may vary based on pressure if [pressureSensitive] is true.
  final double baseWidth;

  /// Stroke opacity [0.0, 1.0]. Applied on top of color alpha.
  final double opacity;

  /// Whether stroke width should respond to stylus pressure.
  final bool pressureSensitive;

  /// Whether stroke width should respond to stylus tilt.
  final bool tiltSensitive;

  /// Minimum width multiplier when pressure is 0.
  /// Actual min width = baseWidth * minWidthFactor.
  final double minWidthFactor;

  /// Maximum width multiplier when pressure is 1.
  /// Actual max width = baseWidth * maxWidthFactor.
  final double maxWidthFactor;

  /// Smoothing factor for stroke rendering [0.0, 1.0].
  /// Higher values produce smoother but slightly delayed strokes.
  final double smoothing;

  const StrokeStyle({
    required this.tool,
    required this.color,
    this.baseWidth = 3.0,
    this.opacity = 1.0,
    this.pressureSensitive = true,
    this.tiltSensitive = false,
    this.minWidthFactor = 0.3,
    this.maxWidthFactor = 1.5,
    this.smoothing = 0.5,
  });

  /// Default pen style - black, pressure-sensitive.
  factory StrokeStyle.pen({
    Color color = const Color(0xFF000000),
    double width = 3.0,
  }) {
    return StrokeStyle(
      tool: StrokeTool.pen,
      color: color,
      baseWidth: width,
      pressureSensitive: true,
      minWidthFactor: 0.2,
      maxWidthFactor: 1.8,
    );
  }

  /// Highlighter style - semi-transparent, wider, flat.
  factory StrokeStyle.highlighter({
    Color color = const Color(0xFFFFEB3B),
    double width = 20.0,
  }) {
    return StrokeStyle(
      tool: StrokeTool.highlighter,
      color: color,
      baseWidth: width,
      opacity: 0.35,
      pressureSensitive: false,
      minWidthFactor: 1.0,
      maxWidthFactor: 1.0,
    );
  }

  /// Eraser style - used to identify eraser strokes.
  factory StrokeStyle.eraser({double width = 20.0}) {
    return StrokeStyle(
      tool: StrokeTool.eraser,
      color: const Color(0x00000000),
      baseWidth: width,
      pressureSensitive: false,
      minWidthFactor: 1.0,
      maxWidthFactor: 1.0,
    );
  }

  /// Marker style - constant width, full opacity.
  factory StrokeStyle.marker({
    Color color = const Color(0xFF000000),
    double width = 5.0,
  }) {
    return StrokeStyle(
      tool: StrokeTool.marker,
      color: color,
      baseWidth: width,
      pressureSensitive: false,
      minWidthFactor: 1.0,
      maxWidthFactor: 1.0,
    );
  }

  /// Calculate the actual stroke width for a given pressure value.
  double widthForPressure(double pressure) {
    if (!pressureSensitive) return baseWidth;

    final clampedPressure = pressure.clamp(0.0, 1.0);
    final factor = minWidthFactor + (maxWidthFactor - minWidthFactor) * clampedPressure;
    return baseWidth * factor;
  }

  /// Create a [Paint] object configured for this style.
  Paint toPaint({double? width}) {
    return Paint()
      ..color = color.withValues(alpha: color.a * opacity)
      ..strokeWidth = width ?? baseWidth
      ..strokeCap = tool == StrokeTool.highlighter ? StrokeCap.square : StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
  }

  /// Create a copy with modified properties.
  StrokeStyle copyWith({
    StrokeTool? tool,
    Color? color,
    double? baseWidth,
    double? opacity,
    bool? pressureSensitive,
    bool? tiltSensitive,
    double? minWidthFactor,
    double? maxWidthFactor,
    double? smoothing,
  }) {
    return StrokeStyle(
      tool: tool ?? this.tool,
      color: color ?? this.color,
      baseWidth: baseWidth ?? this.baseWidth,
      opacity: opacity ?? this.opacity,
      pressureSensitive: pressureSensitive ?? this.pressureSensitive,
      tiltSensitive: tiltSensitive ?? this.tiltSensitive,
      minWidthFactor: minWidthFactor ?? this.minWidthFactor,
      maxWidthFactor: maxWidthFactor ?? this.maxWidthFactor,
      smoothing: smoothing ?? this.smoothing,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StrokeStyle &&
        other.tool == tool &&
        other.color == color &&
        other.baseWidth == baseWidth &&
        other.opacity == opacity &&
        other.pressureSensitive == pressureSensitive;
  }

  @override
  int get hashCode => Object.hash(tool, color, baseWidth, opacity, pressureSensitive);
}
