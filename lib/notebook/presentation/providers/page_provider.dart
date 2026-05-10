import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../notebook/domain/entities/page.dart';
import '../../../rendering/painters/background_painter.dart';
import '../../../rendering/engine/stroke_engine.dart';
import '../../../storage/file_storage/page_storage.dart';

/// Manages pages within a specific notebook with stroke persistence.
class PageState {
  final String? activeNotebookId;
  final List<NotePage> pages;
  final int currentPageIndex;
  final bool isLoading;

  const PageState({
    this.activeNotebookId,
    this.pages = const [],
    this.currentPageIndex = 0,
    this.isLoading = false,
  });

  NotePage? get currentPage {
    if (pages.isEmpty || currentPageIndex >= pages.length) return null;
    return pages[currentPageIndex];
  }

  PageState copyWith({
    String? activeNotebookId,
    List<NotePage>? pages,
    int? currentPageIndex,
    bool? isLoading,
  }) {
    return PageState(
      activeNotebookId: activeNotebookId ?? this.activeNotebookId,
      pages: pages ?? this.pages,
      currentPageIndex: currentPageIndex ?? this.currentPageIndex,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class PageNotifier extends Notifier<PageState> {
  /// Stroke storage for saving/loading per-page strokes.
  late final MemoryStrokeStorage _storage;

  /// Reference to the stroke engine for save/load operations.
  StrokeEngine? _engine;

  @override
  PageState build() {
    _storage = MemoryStrokeStorage();
    return const PageState();
  }

  /// Set the stroke engine reference for save/load operations.
  void setEngine(StrokeEngine engine) {
    _engine = engine;
  }

  /// Load pages for a notebook. Creates first page if none exist.
  void loadNotebook(String notebookId) {
    final existingPages = state.pages.where((p) => p.notebookId == notebookId).toList();

    if (existingPages.isEmpty) {
      // Create first page
      final firstPage = NotePage(
        notebookId: notebookId,
        pageNumber: 1,
      );
      state = state.copyWith(
        activeNotebookId: notebookId,
        pages: [firstPage],
        currentPageIndex: 0,
      );
      // Load strokes for the first page
      _loadStrokesForCurrentPage();
    } else {
      state = state.copyWith(
        activeNotebookId: notebookId,
        pages: existingPages,
        currentPageIndex: 0,
      );
      _loadStrokesForCurrentPage();
    }
  }

  /// Add a new page to the current notebook.
  void addPage({PageBackground background = PageBackground.dotted}) {
    if (state.activeNotebookId == null) return;

    // Save current page strokes first
    _saveCurrentPageStrokes();

    final newPage = NotePage(
      notebookId: state.activeNotebookId!,
      pageNumber: state.pages.length + 1,
      background: background,
    );

    final newPages = [...state.pages, newPage];
    state = state.copyWith(
      pages: newPages,
      currentPageIndex: newPages.length - 1,
    );

    // Load strokes for new page (will be empty)
    _loadStrokesForCurrentPage();
  }

  /// Navigate to a specific page by index.
  void goToPage(int index) {
    if (index < 0 || index >= state.pages.length) return;
    if (index == state.currentPageIndex) return;

    // Save current page strokes
    _saveCurrentPageStrokes();

    state = state.copyWith(currentPageIndex: index);

    // Load target page strokes
    _loadStrokesForCurrentPage();
  }

  /// Navigate to the next page.
  void nextPage() {
    if (state.currentPageIndex < state.pages.length - 1) {
      goToPage(state.currentPageIndex + 1);
    }
  }

  /// Navigate to the previous page.
  void previousPage() {
    if (state.currentPageIndex > 0) {
      goToPage(state.currentPageIndex - 1);
    }
  }

  /// Delete the current page.
  void deleteCurrentPage() {
    if (state.pages.length <= 1) return;

    // Delete stored strokes for this page
    final pageId = state.currentPage?.id;
    if (pageId != null) {
      _storage.deleteStrokes(pageId);
    }

    final newPages = List<NotePage>.from(state.pages);
    newPages.removeAt(state.currentPageIndex);

    // Re-number pages
    for (int i = 0; i < newPages.length; i++) {
      newPages[i] = newPages[i].copyWith(pageNumber: i + 1);
    }

    final newIndex = state.currentPageIndex >= newPages.length
        ? newPages.length - 1
        : state.currentPageIndex;

    state = state.copyWith(pages: newPages, currentPageIndex: newIndex);

    // Load strokes for the new current page
    _loadStrokesForCurrentPage();
  }

  /// Update the background of the current page.
  void setPageBackground(PageBackground background) {
    if (state.currentPage == null) return;

    final updatedPages = List<NotePage>.from(state.pages);
    updatedPages[state.currentPageIndex] = state.currentPage!.copyWith(
      background: background,
    );

    state = state.copyWith(pages: updatedPages);
  }

  /// Save current page strokes to storage.
  void saveCurrentPage() {
    _saveCurrentPageStrokes();
  }

  // ─── Private Storage Helpers ─────────────────────────────

  void _saveCurrentPageStrokes() {
    if (_engine == null || state.currentPage == null) return;

    final pageId = state.currentPage!.id;
    final strokes = _engine!.completedStrokes;

    _storage.saveStrokes(pageId, strokes);
  }

  void _loadStrokesForCurrentPage() async {
    if (_engine == null || state.currentPage == null) return;

    final pageId = state.currentPage!.id;
    final strokes = await _storage.loadStrokes(pageId);

    _engine!.loadStrokes(strokes);
  }
}

final pageProvider = NotifierProvider<PageNotifier, PageState>(
  PageNotifier.new,
);
