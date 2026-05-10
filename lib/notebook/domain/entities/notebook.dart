import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Represents a notebook — a collection of pages.
class Notebook {
  final String id;
  final String title;
  final String coverColor;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int pageCount;

  Notebook({
    String? id,
    required this.title,
    this.coverColor = '#6C63FF',
    DateTime? createdAt,
    DateTime? updatedAt,
    this.pageCount = 1,
  })  : id = id ?? _uuid.v4(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Notebook copyWith({
    String? title,
    String? coverColor,
    DateTime? updatedAt,
    int? pageCount,
  }) {
    return Notebook(
      id: id,
      title: title ?? this.title,
      coverColor: coverColor ?? this.coverColor,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      pageCount: pageCount ?? this.pageCount,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Notebook && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
