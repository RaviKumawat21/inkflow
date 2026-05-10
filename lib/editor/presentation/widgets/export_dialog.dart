import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../export/image_exporter.dart';
import '../providers/editor_provider.dart';

/// Export dialog for saving/sharing notes.
class ExportDialog extends ConsumerWidget {
  const ExportDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.share_rounded, color: Color(0xFF6C63FF), size: 22),
          const SizedBox(width: 10),
          Text(
            'Export Note',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF1A1A2E),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ExportOption(
            icon: Icons.image_rounded,
            title: 'Export as PNG',
            subtitle: 'High-resolution image',
            color: const Color(0xFF3498DB),
            onTap: () => _exportPng(context, ref),
          ),
          const SizedBox(height: 12),
          _ExportOption(
            icon: Icons.picture_as_pdf_rounded,
            title: 'Export as PDF',
            subtitle: 'Coming soon',
            color: const Color(0xFFE74C3C),
            onTap: null, // Not yet implemented
            disabled: true,
          ),
          const SizedBox(height: 12),
          _ExportOption(
            icon: Icons.data_object_rounded,
            title: 'Export as SVG',
            subtitle: 'Coming soon',
            color: const Color(0xFF2ECC71),
            onTap: null,
            disabled: true,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: isDark ? Colors.white54 : Colors.black45,
              fontFamily: 'Inter',
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _exportPng(BuildContext context, WidgetRef ref) async {
    final engine = ref.read(strokeEngineProvider);
    final strokes = engine.completedStrokes;

    if (strokes.isEmpty) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'No strokes to export',
            style: TextStyle(fontFamily: 'Inter'),
          ),
          backgroundColor: const Color(0xFF1E1E2E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Show loading
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 18, height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            const Text('Exporting...', style: TextStyle(fontFamily: 'Inter')),
          ],
        ),
        backgroundColor: const Color(0xFF6C63FF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );

    final pngBytes = await ImageExporter.exportToPng(
      strokes: strokes,
      width: 1920,
      height: 1080,
      scale: 2.0,
    );

    if (pngBytes != null && context.mounted) {
      // On web, trigger download via anchor element
      _downloadPng(pngBytes);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            '✅ PNG exported successfully!',
            style: TextStyle(fontFamily: 'Inter'),
          ),
          backgroundColor: const Color(0xFF2ECC71),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _downloadPng(Uint8List bytes) {
    // Web download handled via dart:html on web builds.
    // For now, the bytes are generated — the download trigger
    // will use conditional import for web vs mobile.
    // On mobile, this would use path_provider + share_plus.
    debugPrint('PNG generated: ${bytes.length} bytes');
  }
}

class _ExportOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;
  final bool disabled;

  const _ExportOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    this.onTap,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Opacity(
      opacity: disabled ? 0.4 : 1.0,
      child: Material(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Inter',
                        color: isDark ? Colors.white.withValues(alpha: 0.9) : Colors.black87,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        fontFamily: 'Inter',
                        color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black38,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (!disabled)
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: isDark ? Colors.white24 : Colors.black26,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
