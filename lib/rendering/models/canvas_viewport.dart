import 'dart:ui';

/// Represents the current viewport state of the canvas.
///
/// Manages the transformation between world coordinates (where strokes exist)
/// and screen coordinates (where the user sees them). This is the core
/// abstraction for infinite canvas zoom/pan behavior.
class CanvasViewport {
  /// Current pan offset in world coordinates.
  final Offset offset;

  /// Current zoom scale. 1.0 = 100%, 2.0 = 200%, etc.
  final double scale;

  /// Screen size in logical pixels.
  final Size screenSize;

  /// Minimum allowed zoom scale.
  static const double minScale = 0.1;

  /// Maximum allowed zoom scale.
  static const double maxScale = 10.0;

  const CanvasViewport({
    this.offset = Offset.zero,
    this.scale = 1.0,
    this.screenSize = Size.zero,
  });

  /// The visible rectangle in world coordinates.
  /// Used for QuadTree queries to find visible strokes.
  Rect get visibleRect {
    final topLeft = screenToWorld(Offset.zero);
    final bottomRight = screenToWorld(
      Offset(screenSize.width, screenSize.height),
    );
    return Rect.fromPoints(topLeft, bottomRight);
  }

  /// Convert a screen-space point to world-space coordinates.
  Offset screenToWorld(Offset screenPoint) {
    return Offset(
      (screenPoint.dx / scale) - offset.dx,
      (screenPoint.dy / scale) - offset.dy,
    );
  }

  /// Convert a world-space point to screen-space coordinates.
  Offset worldToScreen(Offset worldPoint) {
    return Offset(
      (worldPoint.dx + offset.dx) * scale,
      (worldPoint.dy + offset.dy) * scale,
    );
  }

  /// Create a new viewport with updated offset.
  CanvasViewport pan(Offset delta) {
    return CanvasViewport(
      offset: offset + delta,
      scale: scale,
      screenSize: screenSize,
    );
  }

  /// Create a new viewport with updated scale, centered on a focal point.
  CanvasViewport zoom(double newScale, {Offset? focalPoint}) {
    final clampedScale = newScale.clamp(minScale, maxScale);

    if (focalPoint == null) {
      return CanvasViewport(
        offset: offset,
        scale: clampedScale,
        screenSize: screenSize,
      );
    }

    // Adjust offset to keep the focal point stationary on screen
    final worldFocal = screenToWorld(focalPoint);
    final newOffset = Offset(
      -(worldFocal.dx - focalPoint.dx / clampedScale),
      -(worldFocal.dy - focalPoint.dy / clampedScale),
    );

    return CanvasViewport(
      offset: newOffset,
      scale: clampedScale,
      screenSize: screenSize,
    );
  }

  /// Create a copy with updated screen size.
  CanvasViewport resize(Size newSize) {
    return CanvasViewport(
      offset: offset,
      scale: scale,
      screenSize: newSize,
    );
  }

  /// Create a copy with modified properties.
  CanvasViewport copyWith({
    Offset? offset,
    double? scale,
    Size? screenSize,
  }) {
    return CanvasViewport(
      offset: offset ?? this.offset,
      scale: scale ?? this.scale,
      screenSize: screenSize ?? this.screenSize,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CanvasViewport &&
        other.offset == offset &&
        other.scale == scale &&
        other.screenSize == screenSize;
  }

  @override
  int get hashCode => Object.hash(offset, scale, screenSize);

  @override
  String toString() =>
      'CanvasViewport(offset: $offset, scale: ${scale.toStringAsFixed(2)}, screen: $screenSize)';
}
