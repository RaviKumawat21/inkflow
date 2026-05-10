import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../notebook/domain/entities/notebook.dart';

/// In-memory notebook repository for MVP.
/// Will be replaced with Drift persistence once code generation is complete.
class NotebookState {
  final List<Notebook> notebooks;
  final bool isLoading;

  const NotebookState({
    this.notebooks = const [],
    this.isLoading = false,
  });

  NotebookState copyWith({
    List<Notebook>? notebooks,
    bool? isLoading,
  }) {
    return NotebookState(
      notebooks: notebooks ?? this.notebooks,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class NotebookNotifier extends Notifier<NotebookState> {
  @override
  NotebookState build() {
    // Start with a default notebook
    return NotebookState(
      notebooks: [
        Notebook(
          title: 'My First Notebook',
          coverColor: '#6C63FF',
        ),
      ],
    );
  }

  void createNotebook(String title, {String coverColor = '#6C63FF'}) {
    final notebook = Notebook(title: title, coverColor: coverColor);
    state = state.copyWith(
      notebooks: [...state.notebooks, notebook],
    );
  }

  void renameNotebook(String id, String newTitle) {
    state = state.copyWith(
      notebooks: state.notebooks.map((nb) {
        if (nb.id == id) {
          return nb.copyWith(title: newTitle);
        }
        return nb;
      }).toList(),
    );
  }

  void deleteNotebook(String id) {
    state = state.copyWith(
      notebooks: state.notebooks.where((nb) => nb.id != id).toList(),
    );
  }

  void updateNotebookPageCount(String id, int count) {
    state = state.copyWith(
      notebooks: state.notebooks.map((nb) {
        if (nb.id == id) {
          return nb.copyWith(pageCount: count);
        }
        return nb;
      }).toList(),
    );
  }
}

final notebookProvider = NotifierProvider<NotebookNotifier, NotebookState>(
  NotebookNotifier.new,
);
