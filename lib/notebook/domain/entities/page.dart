import 'package:uuid/uuid.dart';

import '../../../rendering/painters/background_painter.dart';

const _uuid = Uuid();

/// Represents a single page within a notebook.
class NotePage {
  final String id;
  final String notebookId;
  final int pageNumber;
  final PageBackground background;
  final DateTime createdAt;
  final DateTime updatedAt;

  NotePage({
    String? id,
    required this.notebookId,
    required this.pageNumber,
    this.background = PageBackground.dotted,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : id = id ?? _uuid.v4(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  NotePage copyWith({
    int? pageNumber,
    PageBackground? background,
    DateTime? updatedAt,
  }) {
    return NotePage(
      id: id,
      notebookId: notebookId,
      pageNumber: pageNumber ?? this.pageNumber,
      background: background ?? this.background,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is NotePage && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
