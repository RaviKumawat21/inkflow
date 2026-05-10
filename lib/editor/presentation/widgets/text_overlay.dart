import 'package:flutter/material.dart';

import '../../../rendering/engine/text_engine.dart';
import '../../../rendering/models/canvas_viewport.dart';
import '../../../rendering/models/text_element.dart';

/// Overlay widget that renders editable TextFields for text elements.
///
/// This is positioned on top of the canvas and transforms with the viewport
/// so text boxes stay in the correct world-space position.
class TextOverlay extends StatefulWidget {
  final TextEngine textEngine;
  final CanvasViewport viewport;

  const TextOverlay({
    super.key,
    required this.textEngine,
    required this.viewport,
  });

  @override
  State<TextOverlay> createState() => _TextOverlayState();
}

class _TextOverlayState extends State<TextOverlay> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};

  @override
  void initState() {
    super.initState();
    widget.textEngine.addListener(_onTextEngineChanged);
  }

  @override
  void dispose() {
    widget.textEngine.removeListener(_onTextEngineChanged);
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _onTextEngineChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final elements = widget.textEngine.elements;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: elements.map((element) {
        // Transform position to screen space
        final screenPos = widget.viewport.worldToScreen(element.position);
        final scaledFontSize = element.fontSize * widget.viewport.scale;

        // Only show editable TextField for the element being edited
        if (element.isEditing) {
          return _buildEditableText(element, screenPos, scaledFontSize, isDark);
        } else {
          return _buildRenderedText(element, screenPos, scaledFontSize, isDark);
        }
      }).toList(),
    );
  }

  Widget _buildEditableText(
    TextElement element,
    Offset screenPos,
    double scaledFontSize,
    bool isDark,
  ) {
    // Get or create controller
    if (!_controllers.containsKey(element.id)) {
      _controllers[element.id] = TextEditingController(text: element.text);
    }
    if (!_focusNodes.containsKey(element.id)) {
      _focusNodes[element.id] = FocusNode();
    }

    final controller = _controllers[element.id]!;
    final focusNode = _focusNodes[element.id]!;

    // Auto-focus
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!focusNode.hasFocus) {
        focusNode.requestFocus();
      }
    });

    return Positioned(
      left: screenPos.dx,
      top: screenPos.dy,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: element.maxWidth * widget.viewport.scale,
          minWidth: 100,
        ),
        decoration: BoxDecoration(
          border: Border.all(
            color: const Color(0xFF6C63FF),
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(6),
          color: isDark
              ? const Color(0xFF1A1A2E).withValues(alpha: 0.8)
              : Colors.white.withValues(alpha: 0.8),
        ),
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          maxLines: null,
          style: TextStyle(
            fontSize: scaledFontSize.clamp(10.0, 60.0),
            color: element.color,
            fontFamily: element.fontFamily,
          ),
          decoration: const InputDecoration(
            border: InputBorder.none,
            contentPadding: EdgeInsets.all(8),
            isDense: true,
          ),
          onChanged: (text) {
            widget.textEngine.updateText(text);
          },
          onSubmitted: (_) {
            widget.textEngine.stopEditing();
            _controllers.remove(element.id)?.dispose();
            _focusNodes.remove(element.id)?.dispose();
          },
        ),
      ),
    );
  }

  Widget _buildRenderedText(
    TextElement element,
    Offset screenPos,
    double scaledFontSize,
    bool isDark,
  ) {
    return Positioned(
      left: screenPos.dx,
      top: screenPos.dy,
      child: GestureDetector(
        onTap: () => widget.textEngine.startEditing(element.id),
        onPanUpdate: (details) {
          final worldDelta = Offset(
            details.delta.dx / widget.viewport.scale,
            details.delta.dy / widget.viewport.scale,
          );
          widget.textEngine.moveText(
            element.id,
            element.position + worldDelta,
          );
        },
        child: Container(
          constraints: BoxConstraints(
            maxWidth: element.maxWidth * widget.viewport.scale,
          ),
          padding: const EdgeInsets.all(8),
          child: Text(
            element.text,
            style: TextStyle(
              fontSize: scaledFontSize.clamp(10.0, 60.0),
              color: element.color,
              fontFamily: element.fontFamily,
            ),
          ),
        ),
      ),
    );
  }
}
