import 'dart:typed_data';
import 'dart:ui';

import '../../rendering/models/stroke.dart';
import '../../rendering/models/stroke_point.dart';
import '../../rendering/models/stroke_style.dart';

/// Binary serializer for stroke data.
///
/// Custom compact binary format optimized for speed and size:
/// ~16 bytes per point vs ~80+ bytes in JSON (5x reduction).
///
/// Format:
/// ```
/// [version: 4 bytes uint32]
/// [strokeCount: 4 bytes uint32]
/// Per stroke:
///   [idLength: 1 byte][id: N bytes UTF-8]
///   [tool: 1 byte][colorARGB: 4 bytes][width: 4 bytes float32]
///   [opacity: 4 bytes float32]
///   [pressureSensitive: 1 byte bool]
///   [pointCount: 4 bytes uint32]
///   Per point:
///     [x: 4 bytes float32][y: 4 bytes float32]
///     [pressure: 2 bytes uint16 (×10000)][tilt: 2 bytes uint16 (×10000)]
///     [timestamp: 8 bytes int64]
/// ```
class StrokeSerializer {
  static const int _version = 1;

  /// Serialize a list of strokes to compact binary format.
  static Uint8List serialize(List<Stroke> strokes) {
    // Estimate buffer size (generous allocation)
    int estimatedSize = 8; // version + count
    for (final stroke in strokes) {
      estimatedSize += 1 + 36 + 14; // id length + id + style fields
      estimatedSize += 4; // point count
      estimatedSize += stroke.rawPoints.length * 20; // per point
    }

    final buffer = ByteData(estimatedSize + 1024); // Extra padding
    int offset = 0;

    // Header
    buffer.setUint32(offset, _version, Endian.little);
    offset += 4;
    buffer.setUint32(offset, strokes.length, Endian.little);
    offset += 4;

    for (final stroke in strokes) {
      // Stroke ID (variable length string)
      final idBytes = _stringToBytes(stroke.id);
      buffer.setUint8(offset, idBytes.length);
      offset += 1;
      for (final b in idBytes) {
        buffer.setUint8(offset, b);
        offset += 1;
      }

      // Style
      buffer.setUint8(offset, stroke.style.tool.index);
      offset += 1;

      // Color as ARGB
      buffer.setUint32(offset, stroke.style.color.toARGB32(), Endian.little);
      offset += 4;

      // Width
      buffer.setFloat32(offset, stroke.style.baseWidth, Endian.little);
      offset += 4;

      // Opacity
      buffer.setFloat32(offset, stroke.style.opacity, Endian.little);
      offset += 4;

      // Pressure sensitive
      buffer.setUint8(offset, stroke.style.pressureSensitive ? 1 : 0);
      offset += 1;

      // Point count
      buffer.setUint32(offset, stroke.rawPoints.length, Endian.little);
      offset += 4;

      // Points
      for (final point in stroke.rawPoints) {
        buffer.setFloat32(offset, point.x, Endian.little);
        offset += 4;
        buffer.setFloat32(offset, point.y, Endian.little);
        offset += 4;

        // Pressure as uint16 (multiply by 10000 for precision)
        buffer.setUint16(
          offset,
          (point.pressure * 10000).round().clamp(0, 65535),
          Endian.little,
        );
        offset += 2;

        // Tilt as uint16
        buffer.setUint16(
          offset,
          (point.tilt * 10000).round().clamp(0, 65535),
          Endian.little,
        );
        offset += 2;

        // Timestamp as int64
        buffer.setInt64(offset, point.timestamp, Endian.little);
        offset += 8;
      }
    }

    // Return only the used portion
    return Uint8List.view(buffer.buffer, 0, offset);
  }

  /// Deserialize binary data back to a list of strokes.
  static List<Stroke> deserialize(Uint8List data) {
    if (data.isEmpty) return [];

    final buffer = ByteData.view(data.buffer, data.offsetInBytes, data.length);
    int offset = 0;

    // Header
    final version = buffer.getUint32(offset, Endian.little);
    offset += 4;
    if (version != _version) {
      throw FormatException('Unsupported stroke format version: $version');
    }

    final strokeCount = buffer.getUint32(offset, Endian.little);
    offset += 4;

    final strokes = <Stroke>[];

    for (int s = 0; s < strokeCount; s++) {
      // ID
      final idLength = buffer.getUint8(offset);
      offset += 1;
      final idBytes = Uint8List(idLength);
      for (int i = 0; i < idLength; i++) {
        idBytes[i] = buffer.getUint8(offset);
        offset += 1;
      }
      final id = _bytesToString(idBytes);

      // Style
      final toolIndex = buffer.getUint8(offset);
      offset += 1;
      final tool = StrokeTool.values[toolIndex.clamp(0, StrokeTool.values.length - 1)];

      final colorArgb = buffer.getUint32(offset, Endian.little);
      offset += 4;
      final color = Color(colorArgb);

      final width = buffer.getFloat32(offset, Endian.little);
      offset += 4;

      final opacity = buffer.getFloat32(offset, Endian.little);
      offset += 4;

      final pressureSensitive = buffer.getUint8(offset) == 1;
      offset += 1;

      final style = StrokeStyle(
        tool: tool,
        color: color,
        baseWidth: width,
        opacity: opacity,
        pressureSensitive: pressureSensitive,
      );

      // Points
      final pointCount = buffer.getUint32(offset, Endian.little);
      offset += 4;

      final points = <StrokePoint>[];
      for (int p = 0; p < pointCount; p++) {
        final x = buffer.getFloat32(offset, Endian.little);
        offset += 4;
        final y = buffer.getFloat32(offset, Endian.little);
        offset += 4;

        final pressureRaw = buffer.getUint16(offset, Endian.little);
        offset += 2;
        final pressure = pressureRaw / 10000.0;

        final tiltRaw = buffer.getUint16(offset, Endian.little);
        offset += 2;
        final tilt = tiltRaw / 10000.0;

        final timestamp = buffer.getInt64(offset, Endian.little);
        offset += 8;

        points.add(StrokePoint(
          x: x,
          y: y,
          pressure: pressure,
          tilt: tilt,
          timestamp: timestamp,
        ));
      }

      strokes.add(Stroke(
        id: id,
        style: style,
        rawPoints: points,
        isActive: false,
      ));
    }

    return strokes;
  }

  static List<int> _stringToBytes(String s) {
    return s.codeUnits;
  }

  static String _bytesToString(Uint8List bytes) {
    return String.fromCharCodes(bytes);
  }
}
