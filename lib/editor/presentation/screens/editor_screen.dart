import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../notebook/presentation/providers/notebook_provider.dart';
import '../../../notebook/presentation/providers/page_provider.dart';
import '../providers/editor_provider.dart';
import '../widgets/canvas_area.dart';
import '../widgets/page_navigator.dart';
import '../widgets/toolbar.dart';

/// The main editor screen for note-taking.
///
/// Receives a [notebookId] to load the correct notebook's pages.
/// Composites canvas, toolbar, page navigator, and title bar.
class EditorScreen extends ConsumerStatefulWidget {
  final String notebookId;

  const EditorScreen({super.key, required this.notebookId});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Wire the stroke engine to the page provider for persistence
      final engine = ref.read(strokeEngineProvider);
      final pageNotifier = ref.read(pageProvider.notifier);
      pageNotifier.setEngine(engine);

      // Load pages and strokes for this notebook
      pageNotifier.loadNotebook(widget.notebookId);
    });
  }

  @override
  void dispose() {
    // Save current page strokes before leaving
    ref.read(pageProvider.notifier).saveCurrentPage();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strokeCount = ref.watch(strokeCountProvider);
    final notebookState = ref.watch(notebookProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Find the notebook title
    final notebook = notebookState.notebooks
        .where((nb) => nb.id == widget.notebookId)
        .firstOrNull;
    final title = notebook?.title ?? 'Untitled';

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0D0D1A) : const Color(0xFFF8F9FC),
      body: SafeArea(
        child: Stack(
          children: [
            // Main canvas
            const Positioned.fill(
              child: CanvasArea(),
            ),

            // Toolbar
            const EditorToolbar(),

            // Page navigator
            const PageNavigator(),

            // Stroke count indicator
            Positioned(
              top: 16,
              right: 16,
              child: AnimatedOpacity(
                opacity: strokeCount > 0 ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E1E2E).withValues(alpha: 0.8)
                        : Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.black.withValues(alpha: 0.04),
                    ),
                  ),
                  child: Text(
                    '$strokeCount strokes',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.5)
                          : Colors.black.withValues(alpha: 0.4),
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),

            // Title bar with back button
            Positioned(
              top: 16,
              left: 16,
              child: Row(
                children: [
                  // Back button
                  Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1E1E2E).withValues(alpha: 0.8)
                          : Colors.white.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.black.withValues(alpha: 0.04),
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        onTap: () => context.go('/'),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.7)
                                : Colors.black.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Notebook title
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1E1E2E).withValues(alpha: 0.8)
                          : Colors.white.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.black.withValues(alpha: 0.04),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.water_drop_rounded,
                          size: 16,
                          color: Color(0xFF6C63FF),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.9)
                                : Colors.black87,
                            fontFamily: 'Inter',
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
