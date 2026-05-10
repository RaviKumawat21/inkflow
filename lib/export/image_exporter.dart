import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../rendering/models/stroke.dart';
import '../../rendering/models/stroke_style.dart';

/// Exports strokes to a PNG image byte buffer.
///
/// For web platform, we generate a PNG using Flutter's
/// PictureRecorder and Canvas APIs. Full PDF export
/// requires dart:io which is unavailable on web — this
/// will be activated for mobile/desktop builds.
class ImageExporter {
  /// Render strokes to a PNG image.
  ///
  /// [strokes] - The strokes to render.
  /// [width] - Image width in pixels.
  /// [height] - Image height in pixels.
  /// [backgroundColor] - Background color.
  /// [scale] - Resolution scale factor (2.0 for retina).
  ///
  /// Returns PNG bytes.
  static Future<Uint8List?> exportToPng({
    required List<Stroke> strokes,
    required double width,
    required double height,
    Color backgroundColor = Colors.white,
    double scale = 2.0,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    final scaledWidth = width * scale;
    final scaledHeight = height * scale;

    // Apply scale
    canvas.scale(scale);

    // Draw background
    final bgPaint = Paint()..color = backgroundColor;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      bgPaint,
    );

    // Calculate bounding box of all strokes
    Rect? allStrokesBounds;
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      if (allStrokesBounds == null) {
        allStrokesBounds = stroke.boundingBox;
      } else {
        allStrokesBounds = allStrokesBounds.expandToInclude(stroke.boundingBox);
      }
    }

    // Center strokes in the image with padding
    if (allStrokesBounds != null) {
      const padding = 40.0;
      final contentWidth = allStrokesBounds.width + padding * 2;
      final contentHeight = allStrokesBounds.height + padding * 2;

      final scaleX = width / contentWidth;
      final scaleY = height / contentHeight;
      final fitScale = scaleX < scaleY ? scaleX : scaleY;

      final offsetX = (width - allStrokesBounds.width * fitScale) / 2 -
          allStrokesBounds.left * fitScale;
      final offsetY = (height - allStrokesBounds.height * fitScale) / 2 -
          allStrokesBounds.top * fitScale;

      canvas.translate(offsetX, offsetY);
      canvas.scale(fitScale);
    }

    // Render all strokes
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      if (stroke.style.tool == StrokeTool.eraser) continue;

      if (stroke.style.pressureSensitive && stroke.rawPoints.length > 1) {
        _drawPressureSensitive(canvas, stroke);
      } else {
        final paint = stroke.style.toPaint();
        canvas.drawPath(stroke.path, paint);
      }
    }

    // Convert to image
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      scaledWidth.toInt(),
      scaledHeight.toInt(),
    );

    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();

    return byteData?.buffer.asUint8List();
  }

  static void _drawPressureSensitive(Canvas canvas, Stroke stroke) {
    final points = stroke.rawPoints;
    final paint = stroke.style.toPaint();

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];

      final avgPressure = (p1.pressure + p2.pressure) / 2;
      paint.strokeWidth = stroke.style.widthForPressure(avgPressure);

      canvas.drawLine(p1.toOffset(), p2.toOffset(), paint);
    }
  }
}
