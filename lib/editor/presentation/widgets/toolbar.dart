// dart:ui types provided by material.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../rendering/models/stroke_style.dart';
import '../../../rendering/painters/background_painter.dart';
import '../providers/editor_provider.dart';
import '../providers/tool_provider.dart';
import 'export_dialog.dart';

/// Floating toolbar for tool selection and actions.
///
/// Positioned at the bottom of the editor screen with a glassmorphic
/// design. Provides quick access to drawing tools, undo/redo, and
/// color/width controls.
class EditorToolbar extends ConsumerStatefulWidget {
  const EditorToolbar({super.key});

  @override
  ConsumerState<EditorToolbar> createState() => _EditorToolbarState();
}

class _EditorToolbarState extends ConsumerState<EditorToolbar> {
  bool _showColorPicker = false;
  bool _showWidthSlider = false;

  static const _presetColors = [
    Color(0xFF1A1A2E), // Deep Navy
    Color(0xFFE74C3C), // Red
    Color(0xFF3498DB), // Blue
    Color(0xFF2ECC71), // Green
    Color(0xFFF39C12), // Orange
    Color(0xFF9B59B6), // Purple
    Color(0xFF1ABC9C), // Teal
    Color(0xFFE91E63), // Pink
    Color(0xFFFFEB3B), // Yellow (highlighter)
    Color(0xFFFFFFFF), // White
  ];

  @override
  Widget build(BuildContext context) {
    final toolState = ref.watch(toolProvider);
    final engine = ref.watch(strokeEngineProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned(
      bottom: 24,
      left: 24,
      right: 24,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Color picker panel
          if (_showColorPicker) _buildColorPicker(toolState, isDark),

          // Width slider panel
          if (_showWidthSlider) _buildWidthSlider(toolState, isDark),

          const SizedBox(height: 8),

          // Main toolbar
          _buildMainToolbar(toolState, engine, isDark),
        ],
      ),
    );
  }

  Widget _buildMainToolbar(ToolState toolState, dynamic engine, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E1E2E).withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Pen tool
          _toolButton(
            icon: Icons.edit,
            label: 'Pen',
            isActive: toolState.activeTool == StrokeTool.pen,
            onTap: () => ref.read(toolProvider.notifier).selectPen(),
            isDark: isDark,
          ),
          const SizedBox(width: 4),

          // Highlighter
          _toolButton(
            icon: Icons.highlight,
            label: 'Highlight',
            isActive: toolState.activeTool == StrokeTool.highlighter,
            onTap: () => ref.read(toolProvider.notifier).selectHighlighter(),
            isDark: isDark,
          ),
          const SizedBox(width: 4),

          // Marker
          _toolButton(
            icon: Icons.brush,
            label: 'Marker',
            isActive: toolState.activeTool == StrokeTool.marker,
            onTap: () => ref.read(toolProvider.notifier).selectMarker(),
            isDark: isDark,
          ),
          const SizedBox(width: 4),

          // Eraser
          _toolButton(
            icon: Icons.auto_fix_high,
            label: 'Eraser',
            isActive: toolState.activeTool == StrokeTool.eraser,
            onTap: () => ref.read(toolProvider.notifier).selectEraser(),
            isDark: isDark,
          ),
          const SizedBox(width: 4),

          // Lasso select
          _toolButton(
            icon: Icons.crop_free_rounded,
            label: 'Select',
            isActive: toolState.activeTool == StrokeTool.lasso,
            onTap: () => ref.read(toolProvider.notifier).selectLasso(),
            isDark: isDark,
          ),
          const SizedBox(width: 4),

          // Text tool
          _toolButton(
            icon: Icons.text_fields_rounded,
            label: 'Text',
            isActive: toolState.activeTool == StrokeTool.text,
            onTap: () => ref.read(toolProvider.notifier).selectText(),
            isDark: isDark,
          ),

          // Divider
          _divider(isDark),

          // Color button
          _colorButton(toolState, isDark),
          const SizedBox(width: 4),

          // Width button
          _widthButton(toolState, isDark),

          // Divider
          _divider(isDark),

          // Undo
          _actionButton(
            icon: Icons.undo_rounded,
            onTap: engine.canUndo
                ? () => ref.read(strokeEngineProvider).undo()
                : null,
            isDark: isDark,
          ),
          const SizedBox(width: 4),

          // Redo
          _actionButton(
            icon: Icons.redo_rounded,
            onTap: engine.canRedo
                ? () => ref.read(strokeEngineProvider).redo()
                : null,
            isDark: isDark,
          ),

          // Divider
          _divider(isDark),

          // Background toggle
          _actionButton(
            icon: Icons.grid_4x4_rounded,
            onTap: () => _cycleBackground(),
            isDark: isDark,
          ),

          // Divider
          _divider(isDark),

          // Export
          _actionButton(
            icon: Icons.share_rounded,
            onTap: () => showDialog(
              context: context,
              builder: (_) => const ExportDialog(),
            ),
            isDark: isDark,
          ),
          const SizedBox(width: 4),

          // Clear canvas
          _actionButton(
            icon: Icons.delete_sweep_rounded,
            onTap: () => _confirmClear(engine),
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _toolButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final activeColor = const Color(0xFF6C63FF);

    return Tooltip(
      message: label,
      child: Material(
        color: isActive
            ? activeColor.withValues(alpha: 0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(10),
            child: Icon(
              icon,
              size: 22,
              color: isActive
                  ? activeColor
                  : isDark
                      ? Colors.white.withValues(alpha: 0.6)
                      : Colors.black.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    VoidCallback? onTap,
    required bool isDark,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(10),
          child: Icon(
            icon,
            size: 22,
            color: onTap != null
                ? (isDark ? Colors.white.withValues(alpha: 0.6) : Colors.black.withValues(alpha: 0.5))
                : (isDark ? Colors.white.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.15)),
          ),
        ),
      ),
    );
  }

  Widget _colorButton(ToolState toolState, bool isDark) {
    return Tooltip(
      message: 'Color',
      child: Material(
        color: _showColorPicker
            ? const Color(0xFF6C63FF).withValues(alpha: 0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => setState(() {
            _showColorPicker = !_showColorPicker;
            _showWidthSlider = false;
          }),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(10),
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: toolState.currentStyle.color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark ? Colors.white30 : Colors.black26,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _widthButton(ToolState toolState, bool isDark) {
    return Tooltip(
      message: 'Stroke Width',
      child: Material(
        color: _showWidthSlider
            ? const Color(0xFF6C63FF).withValues(alpha: 0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => setState(() {
            _showWidthSlider = !_showWidthSlider;
            _showColorPicker = false;
          }),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(10),
            child: Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              child: Container(
                width: (toolState.currentStyle.baseWidth).clamp(4.0, 18.0),
                height: (toolState.currentStyle.baseWidth).clamp(4.0, 18.0),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white60 : Colors.black54,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildColorPicker(ToolState toolState, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E1E2E).withValues(alpha: 0.95)
            : Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 12,
          ),
        ],
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _presetColors.map((color) {
          final isSelected = toolState.currentStyle.color.toARGB32() == color.toARGB32();
          return GestureDetector(
            onTap: () {
              ref.read(toolProvider.notifier).setColor(color);
              setState(() => _showColorPicker = false);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF6C63FF)
                      : (isDark ? Colors.white24 : Colors.black12),
                  width: isSelected ? 3 : 1.5,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: const Color(0xFF6C63FF).withValues(alpha: 0.4),
                          blurRadius: 8,
                        )
                      ]
                    : null,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildWidthSlider(ToolState toolState, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E1E2E).withValues(alpha: 0.95)
            : Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Small dot
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: isDark ? Colors.white54 : Colors.black45,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(
            width: 200,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: const Color(0xFF6C63FF),
                inactiveTrackColor: isDark ? Colors.white12 : Colors.black12,
                thumbColor: const Color(0xFF6C63FF),
                overlayColor: const Color(0xFF6C63FF).withValues(alpha: 0.15),
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              ),
              child: Slider(
                value: toolState.currentStyle.baseWidth,
                min: 1.0,
                max: 30.0,
                onChanged: (value) {
                  ref.read(toolProvider.notifier).setWidth(value);
                },
              ),
            ),
          ),
          // Large dot
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: isDark ? Colors.white54 : Colors.black45,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(bool isDark) {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08),
    );
  }

  void _cycleBackground() {
    final current = ref.read(toolProvider).background;
    final values = PageBackground.values;
    final nextIndex = (values.indexOf(current) + 1) % values.length;
    ref.read(toolProvider.notifier).setBackground(values[nextIndex]);
  }

  void _confirmClear(dynamic engine) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Clear Canvas?',
          style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'This will remove all strokes on the current page. This action can be undone.',
          style: TextStyle(fontFamily: 'Inter'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(fontFamily: 'Inter')),
          ),
          FilledButton(
            onPressed: () {
              ref.read(strokeEngineProvider).clearAll();
              Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text(
              'Clear',
              style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
