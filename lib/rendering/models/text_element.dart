import 'dart:ui';

import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Represents an editable text element on the canvas.
class TextElement {
  final String id;

  /// Position in world coordinates (top-left corner).
  final Offset position;

  /// The text content.
  final String text;

  /// Font size in logical pixels.
  final double fontSize;

  /// Font family name.
  final String fontFamily;

  /// Text color.
  final Color color;

  /// Whether this element is currently being edited.
  final bool isEditing;

  /// Width constraint for text wrapping (0 = no constraint).
  final double maxWidth;

  /// Timestamp when created.
  final int createdAt;

  TextElement({
    String? id,
    required this.position,
    this.text = '',
    this.fontSize = 18.0,
    this.fontFamily = 'Inter',
    this.color = const Color(0xFFFFFFFF),
    this.isEditing = false,
    this.maxWidth = 300.0,
    int? createdAt,
  })  : id = id ?? _uuid.v4(),
        createdAt = createdAt ?? DateTime.now().microsecondsSinceEpoch;

  TextElement copyWith({
    Offset? position,
    String? text,
    double? fontSize,
    String? fontFamily,
    Color? color,
    bool? isEditing,
    double? maxWidth,
  }) {
    return TextElement(
      id: id,
      position: position ?? this.position,
      text: text ?? this.text,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      color: color ?? this.color,
      isEditing: isEditing ?? this.isEditing,
      maxWidth: maxWidth ?? this.maxWidth,
      createdAt: createdAt,
    );
  }

  bool get isEmpty => text.trim().isEmpty;
  bool get isNotEmpty => text.trim().isNotEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is TextElement && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
