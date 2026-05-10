import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../rendering/cache/stroke_cache.dart';
import '../../../rendering/engine/input_filter.dart';
import '../../../rendering/engine/selection_engine.dart';
import '../../../rendering/engine/stroke_engine.dart';
import '../../../rendering/models/canvas_viewport.dart';
import '../../../rendering/models/stroke_point.dart';
import '../../../rendering/models/stroke_style.dart';
import '../../../rendering/painters/active_stroke_painter.dart';
import '../../../rendering/painters/background_painter.dart';
import '../../../rendering/painters/canvas_painter.dart';
import '../../../rendering/painters/selection_painter.dart';
import '../providers/editor_provider.dart';
import '../providers/tool_provider.dart';
import 'text_overlay.dart';

/// The main canvas area that composites all rendering layers.
///
/// Architecture (bottom to top):
/// 1. Background layer (grid/ruled/dots) — own RepaintBoundary
/// 2. Completed strokes layer (cached Picture) — own RepaintBoundary
/// 3. Active stroke layer (live drawing) — own RepaintBoundary
/// 4. Selection layer (lasso + handles) — own RepaintBoundary
/// 5. Gesture/input handler (Listener widget)
class CanvasArea extends ConsumerStatefulWidget {
  const CanvasArea({super.key});

  @override
  ConsumerState<CanvasArea> createState() => _CanvasAreaState();
}

class _CanvasAreaState extends ConsumerState<CanvasArea> {
  final InputFilter _inputFilter = InputFilter(stylusOnlyMode: false);
  final StrokeCache _strokeCache = StrokeCache();
  final SelectionEngine _selectionEngine = SelectionEngine();
  final TransformationController _transformController = TransformationController();

  CanvasViewport _viewport = const CanvasViewport();
  bool _isNavigating = false;

  @override
  void dispose() {
    _strokeCache.dispose();
    _selectionEngine.dispose();
    _transformController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engine = ref.watch(strokeEngineProvider);
    final textEngine = ref.watch(textEngineProvider);
    final toolState = ref.watch(toolProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        _viewport = _viewport.copyWith(
          screenSize: Size(constraints.maxWidth, constraints.maxHeight),
        );

        return GestureDetector(
          // Two-finger pan/zoom for navigation
          onScaleStart: _onScaleStart,
          onScaleUpdate: _onScaleUpdate,
          onScaleEnd: _onScaleEnd,
          child: Listener(
            // Raw pointer events for lowest latency drawing
            onPointerDown: (event) => _onPointerDown(event, engine, toolState),
            onPointerMove: (event) => _onPointerMove(event, engine, toolState),
            onPointerUp: (event) => _onPointerUp(event, engine, toolState),
            onPointerCancel: (event) => _onPointerCancel(event, engine),
            behavior: HitTestBehavior.opaque,
            child: Stack(
              children: [
                // Layer 1: Background
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: BackgroundPainter(
                        background: toolState.background,
                        scale: _viewport.scale,
                        lineColor: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.grey.withValues(alpha: 0.15),
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),

                // Layer 2: Completed strokes (cached)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: CanvasPainter(
                        engine: engine,
                        viewport: _viewport,
                        cache: _strokeCache,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),

                // Layer 3: Active stroke (live drawing)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: ActiveStrokePainter(
                        engine: engine,
                        viewport: _viewport,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),

                // Layer 4: Selection overlay (lasso + handles)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: SelectionPainter(
                        selectionEngine: _selectionEngine,
                        viewport: _viewport,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),

                // Layer 5: Text elements
                Positioned.fill(
                  child: TextOverlay(
                    textEngine: textEngine,
                    viewport: _viewport,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─── Pointer Event Handlers ──────────────────────────────

  void _onPointerDown(PointerEvent event, StrokeEngine engine, ToolState toolState) {
    final result = _inputFilter.filterPointerDown(
      pointerKind: event.kind,
      pointerId: event.pointer,
      position: event.localPosition,
      radiusMajor: event.radiusMajor,
    );

    if (!result.accepted) return;

    final worldPoint = _viewport.screenToWorld(event.localPosition);

    if (toolState.activeTool == StrokeTool.lasso) {
      // Check if clicking on existing selection (drag mode)
      if (_selectionEngine.hasSelection) {
        _selectionEngine.beginDrag(worldPoint);
        if (_selectionEngine.activeHandle != null) return;
        // If not on handle/selection, start new lasso
        _selectionEngine.clearSelection();
      }
      _selectionEngine.beginLasso(worldPoint);
    } else if (toolState.activeTool == StrokeTool.eraser) {
      // Clear selection when erasing
      _selectionEngine.clearSelection();
      engine.eraseAt(worldPoint, radius: toolState.currentStyle.baseWidth / 2);
    } else if (toolState.activeTool == StrokeTool.text) {
      // Text tool: create or edit text at tap position
      final textEngine = ref.read(textEngineProvider);
      final hit = textEngine.hitTest(worldPoint);
      if (hit != null) {
        textEngine.startEditing(hit.id);
      } else {
        textEngine.stopEditing();
        textEngine.createText(
          worldPoint,
          color: toolState.currentStyle.color,
        );
      }
    } else {
      // Clear selection when drawing
      _selectionEngine.clearSelection();
      final point = StrokePoint(
        x: worldPoint.dx,
        y: worldPoint.dy,
        pressure: event.pressure,
        tilt: event.tilt,
        timestamp: event.timeStamp.inMicroseconds,
      );
      engine.beginStroke(point, toolState.currentStyle);
    }
  }

  void _onPointerMove(PointerEvent event, StrokeEngine engine, ToolState toolState) {
    final result = _inputFilter.filterPointerMove(
      pointerId: event.pointer,
      position: event.localPosition,
      radiusMajor: event.radiusMajor,
    );

    if (!result.accepted) return;

    final worldPoint = _viewport.screenToWorld(event.localPosition);

    if (toolState.activeTool == StrokeTool.lasso) {
      if (_selectionEngine.activeHandle != null) {
        _selectionEngine.updateDrag(worldPoint);
      } else if (_selectionEngine.isDrawingLasso) {
        _selectionEngine.updateLasso(worldPoint);
      }
    } else if (toolState.activeTool == StrokeTool.eraser) {
      engine.eraseAt(worldPoint, radius: toolState.currentStyle.baseWidth / 2);
    } else if (engine.isDrawing) {
      final point = StrokePoint(
        x: worldPoint.dx,
        y: worldPoint.dy,
        pressure: event.pressure,
        tilt: event.tilt,
        timestamp: event.timeStamp.inMicroseconds,
      );
      engine.updateStroke(point);
    }
  }

  void _onPointerUp(PointerEvent event, StrokeEngine engine, ToolState toolState) {
    _inputFilter.handlePointerUp(event.pointer);

    if (toolState.activeTool == StrokeTool.lasso) {
      if (_selectionEngine.activeHandle != null) {
        _selectionEngine.endDrag();
        // Apply transform to actual strokes
        _applySelectionTransform(engine);
      } else if (_selectionEngine.isDrawingLasso) {
        _selectionEngine.endLasso(engine.completedStrokes);
      }
    } else if (engine.isDrawing) {
      engine.endStroke();
      _strokeCache.invalidate();
    }
  }

  void _onPointerCancel(PointerEvent event, StrokeEngine engine) {
    _inputFilter.handlePointerUp(event.pointer);

    if (engine.isDrawing) {
      engine.cancelStroke();
    }
    if (_selectionEngine.isDrawingLasso) {
      _selectionEngine.clearSelection();
    }
  }

  /// Apply the selection transform to actual stroke data in the engine.
  void _applySelectionTransform(StrokeEngine engine) {
    final modifiedStrokes = _selectionEngine.applyTransform();
    if (modifiedStrokes.isEmpty) return;

    // Remove old strokes and add modified ones
    for (final original in _selectionEngine.selection!.strokes) {
      engine.eraseAt(original.boundingBox.center, radius: 0.1);
    }
    for (final modified in modifiedStrokes) {
      engine.loadStrokes([...engine.completedStrokes, modified]);
    }

    _strokeCache.invalidate();
    _selectionEngine.clearSelection();
  }

  // ─── Scale/Pan Gesture Handlers ──────────────────────────

  Offset? _lastFocalPoint;
  double? _lastScale;

  void _onScaleStart(ScaleStartDetails details) {
    if (details.pointerCount < 2) return;
    _isNavigating = true;
    _lastFocalPoint = details.localFocalPoint;
    _lastScale = _viewport.scale;

    // Cancel any active drawing
    final engine = ref.read(strokeEngineProvider);
    if (engine.isDrawing) {
      engine.cancelStroke();
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (!_isNavigating || details.pointerCount < 2) return;

    setState(() {
      // Apply zoom
      if (_lastScale != null) {
        final newScale = _lastScale! * details.scale;
        _viewport = _viewport.zoom(newScale, focalPoint: details.localFocalPoint);
      }

      // Apply pan
      if (_lastFocalPoint != null) {
        final delta = details.localFocalPoint - _lastFocalPoint!;
        final scaledDelta = Offset(
          delta.dx / _viewport.scale,
          delta.dy / _viewport.scale,
        );
        _viewport = _viewport.pan(scaledDelta);
        _lastFocalPoint = details.localFocalPoint;
      }

      _strokeCache.invalidate();
    });
  }

  void _onScaleEnd(ScaleEndDetails details) {
    _isNavigating = false;
    _lastFocalPoint = null;
    _lastScale = null;
  }
}
