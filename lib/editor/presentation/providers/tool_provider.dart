import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../rendering/models/stroke_style.dart';
import '../../../rendering/painters/background_painter.dart';

/// State for the currently selected drawing tool and its configuration.
class ToolState {
  final StrokeTool activeTool;
  final StrokeStyle currentStyle;
  final PageBackground background;

  const ToolState({
    this.activeTool = StrokeTool.pen,
    required this.currentStyle,
    this.background = PageBackground.dotted,
  });

  ToolState copyWith({
    StrokeTool? activeTool,
    StrokeStyle? currentStyle,
    PageBackground? background,
  }) {
    return ToolState(
      activeTool: activeTool ?? this.activeTool,
      currentStyle: currentStyle ?? this.currentStyle,
      background: background ?? this.background,
    );
  }
}

/// Manages tool selection and style configuration.
///
/// Uses Riverpod's Notifier (v2 API) instead of the deprecated StateNotifier.
class ToolNotifier extends Notifier<ToolState> {
  @override
  ToolState build() {
    return ToolState(currentStyle: StrokeStyle.pen());
  }

  void selectPen({Color? color, double? width}) {
    state = state.copyWith(
      activeTool: StrokeTool.pen,
      currentStyle: StrokeStyle.pen(
        color: color ?? state.currentStyle.color,
        width: width ?? 3.0,
      ),
    );
  }

  void selectHighlighter({Color? color, double? width}) {
    state = state.copyWith(
      activeTool: StrokeTool.highlighter,
      currentStyle: StrokeStyle.highlighter(
        color: color ?? const Color(0xFFFFEB3B),
        width: width ?? 20.0,
      ),
    );
  }

  void selectEraser({double? width}) {
    state = state.copyWith(
      activeTool: StrokeTool.eraser,
      currentStyle: StrokeStyle.eraser(width: width ?? 20.0),
    );
  }

  void selectMarker({Color? color, double? width}) {
    state = state.copyWith(
      activeTool: StrokeTool.marker,
      currentStyle: StrokeStyle.marker(
        color: color ?? const Color(0xFF000000),
        width: width ?? 5.0,
      ),
    );
  }

  void setColor(Color color) {
    state = state.copyWith(
      currentStyle: state.currentStyle.copyWith(color: color),
    );
  }

  void setWidth(double width) {
    state = state.copyWith(
      currentStyle: state.currentStyle.copyWith(baseWidth: width),
    );
  }

  void setBackground(PageBackground background) {
    state = state.copyWith(background: background);
  }

  void selectLasso() {
    state = state.copyWith(activeTool: StrokeTool.lasso);
  }

  void selectText() {
    state = state.copyWith(activeTool: StrokeTool.text);
  }
}

/// Riverpod provider for tool state using v2 Notifier API.
final toolProvider = NotifierProvider<ToolNotifier, ToolState>(
  ToolNotifier.new,
);
