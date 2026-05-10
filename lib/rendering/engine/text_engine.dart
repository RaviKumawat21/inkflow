import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../models/text_element.dart';

/// Engine for managing text elements on the canvas.
class TextEngine extends ChangeNotifier {
  /// All text elements on the current page.
  final List<TextElement> _elements = [];
  List<TextElement> get elements => List.unmodifiable(_elements);

  /// The text element currently being edited (if any).
  String? _editingId;
  String? get editingId => _editingId;

  /// Get the element being edited.
  TextElement? get editingElement {
    if (_editingId == null) return null;
    return _elements.where((e) => e.id == _editingId).firstOrNull;
  }

  /// Create a new text element at the given position and start editing.
  TextElement createText(Offset position, {Color color = const Color(0xFFFFFFFF)}) {
    final element = TextElement(
      position: position,
      color: color,
      isEditing: true,
    );
    _elements.add(element);
    _editingId = element.id;
    notifyListeners();
    return element;
  }

  /// Start editing an existing text element.
  void startEditing(String id) {
    // Stop editing previous element
    _stopEditingInternal();

    final index = _elements.indexWhere((e) => e.id == id);
    if (index == -1) return;

    _elements[index] = _elements[index].copyWith(isEditing: true);
    _editingId = id;
    notifyListeners();
  }

  /// Update the text content of the editing element.
  void updateText(String text) {
    if (_editingId == null) return;

    final index = _elements.indexWhere((e) => e.id == _editingId);
    if (index == -1) return;

    _elements[index] = _elements[index].copyWith(text: text);
    notifyListeners();
  }

  /// Stop editing the current text element.
  void stopEditing() {
    _stopEditingInternal();
    notifyListeners();
  }

  void _stopEditingInternal() {
    if (_editingId == null) return;

    final index = _elements.indexWhere((e) => e.id == _editingId);
    if (index != -1) {
      final element = _elements[index].copyWith(isEditing: false);

      // Remove empty text elements
      if (element.isEmpty) {
        _elements.removeAt(index);
      } else {
        _elements[index] = element;
      }
    }

    _editingId = null;
  }

  /// Move a text element to a new position.
  void moveText(String id, Offset newPosition) {
    final index = _elements.indexWhere((e) => e.id == id);
    if (index == -1) return;

    _elements[index] = _elements[index].copyWith(position: newPosition);
    notifyListeners();
  }

  /// Delete a text element.
  void deleteText(String id) {
    _elements.removeWhere((e) => e.id == id);
    if (_editingId == id) _editingId = null;
    notifyListeners();
  }

  /// Set font size for a text element.
  void setFontSize(String id, double size) {
    final index = _elements.indexWhere((e) => e.id == id);
    if (index == -1) return;

    _elements[index] = _elements[index].copyWith(fontSize: size);
    notifyListeners();
  }

  /// Set color for a text element.
  void setTextColor(String id, Color color) {
    final index = _elements.indexWhere((e) => e.id == id);
    if (index == -1) return;

    _elements[index] = _elements[index].copyWith(color: color);
    notifyListeners();
  }

  /// Hit test — find which text element is at the given world position.
  TextElement? hitTest(Offset worldPoint) {
    // Check in reverse order (topmost first)
    for (int i = _elements.length - 1; i >= 0; i--) {
      final element = _elements[i];
      // Approximate bounding box based on text metrics
      final bounds = Rect.fromLTWH(
        element.position.dx,
        element.position.dy,
        element.maxWidth,
        element.fontSize * 2, // Rough height estimate
      );
      if (bounds.inflate(10).contains(worldPoint)) {
        return element;
      }
    }
    return null;
  }

  /// Clear all text elements (for page switching).
  void clearAll() {
    _elements.clear();
    _editingId = null;
    notifyListeners();
  }

  /// Load text elements (for page loading).
  void loadElements(List<TextElement> elements) {
    _elements.clear();
    _elements.addAll(elements);
    _editingId = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _elements.clear();
    super.dispose();
  }
}
