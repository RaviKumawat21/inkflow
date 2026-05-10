import 'dart:ui';

import 'stroke.dart';

/// Represents a group of selected strokes with an optional transform.
class Selection {
  /// The strokes in this selection.
  final List<Stroke> strokes;

  /// The combined bounding box of all selected strokes.
  final Rect bounds;

  /// Current transform being applied (for live preview during drag/resize).
  final SelectionTransform transform;

  const Selection({
    required this.strokes,
    required this.bounds,
    this.transform = const SelectionTransform(),
  });

  bool get isEmpty => strokes.isEmpty;
  bool get isNotEmpty => strokes.isNotEmpty;

  /// Get the transformed bounding box.
  Rect get transformedBounds {
    return Rect.fromLTWH(
      bounds.left + transform.offset.dx,
      bounds.top + transform.offset.dy,
      bounds.width * transform.scaleX,
      bounds.height * transform.scaleY,
    );
  }

  Selection copyWith({
    List<Stroke>? strokes,
    Rect? bounds,
    SelectionTransform? transform,
  }) {
    return Selection(
      strokes: strokes ?? this.strokes,
      bounds: bounds ?? this.bounds,
      transform: transform ?? this.transform,
    );
  }
}

/// Transform state for a selection.
class SelectionTransform {
  /// Translation offset from original position.
  final Offset offset;

  /// Scale factors.
  final double scaleX;
  final double scaleY;

  /// Rotation in radians (future use).
  final double rotation;

  const SelectionTransform({
    this.offset = Offset.zero,
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    this.rotation = 0.0,
  });

  bool get isIdentity =>
      offset == Offset.zero &&
      scaleX == 1.0 &&
      scaleY == 1.0 &&
      rotation == 0.0;

  SelectionTransform copyWith({
    Offset? offset,
    double? scaleX,
    double? scaleY,
    double? rotation,
  }) {
    return SelectionTransform(
      offset: offset ?? this.offset,
      scaleX: scaleX ?? this.scaleX,
      scaleY: scaleY ?? this.scaleY,
      rotation: rotation ?? this.rotation,
    );
  }
}

/// Which handle of the selection box is being dragged.
enum SelectionHandle {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  body, // Dragging the selection itself (move)
}
