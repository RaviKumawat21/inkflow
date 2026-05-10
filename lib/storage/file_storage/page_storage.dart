import 'dart:typed_data';

import '../../rendering/models/stroke.dart';
import 'stroke_serializer.dart';

/// Abstract storage interface for page strokes.
/// Platform-specific implementations provide actual persistence.
abstract class StrokeStorage {
  /// Save strokes for a specific page.
  Future<void> saveStrokes(String pageId, List<Stroke> strokes);

  /// Load strokes for a specific page.
  Future<List<Stroke>> loadStrokes(String pageId);

  /// Delete strokes for a specific page.
  Future<void> deleteStrokes(String pageId);

  /// Check if strokes exist for a page.
  Future<bool> hasStrokes(String pageId);
}

/// In-memory stroke storage.
///
/// Works on all platforms (including web where dart:io is unavailable).
/// Stores serialized binary data in a Map, providing the same
/// serialize/deserialize path as file-based storage for consistency.
///
/// Data persists for the app session. For native platforms,
/// [FileStrokeStorage] can be used instead for disk persistence.
class MemoryStrokeStorage implements StrokeStorage {
  final Map<String, Uint8List> _store = {};

  @override
  Future<void> saveStrokes(String pageId, List<Stroke> strokes) async {
    if (strokes.isEmpty) {
      _store.remove(pageId);
      return;
    }
    _store[pageId] = StrokeSerializer.serialize(strokes);
  }

  @override
  Future<List<Stroke>> loadStrokes(String pageId) async {
    final data = _store[pageId];
    if (data == null) return [];
    return StrokeSerializer.deserialize(data);
  }

  @override
  Future<void> deleteStrokes(String pageId) async {
    _store.remove(pageId);
  }

  @override
  Future<bool> hasStrokes(String pageId) async {
    return _store.containsKey(pageId);
  }

  /// Get storage statistics for debugging.
  Map<String, int> get stats {
    int totalBytes = 0;
    for (final data in _store.values) {
      totalBytes += data.length;
    }
    return {
      'pages': _store.length,
      'totalBytes': totalBytes,
    };
  }
}
