import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../rendering/engine/stroke_engine.dart';
import '../../../rendering/engine/text_engine.dart';

/// Riverpod provider for the StrokeEngine singleton.
///
/// We use a plain Provider that creates a single instance and
/// returns it. The StrokeEngine extends ChangeNotifier internally,
/// and our CustomPainters subscribe to it directly via the
/// `repaint` parameter — so we don't need Riverpod to watch it
/// for widget rebuilds of painters.
///
/// For widgets that DO need to rebuild (toolbar undo/redo state),
/// we use separate derived providers that watch the engine.
final strokeEngineProvider = Provider<StrokeEngine>((ref) {
  final engine = StrokeEngine();
  ref.onDispose(() => engine.dispose());
  return engine;
});

/// Riverpod provider for the TextEngine singleton.
final textEngineProvider = Provider<TextEngine>((ref) {
  final engine = TextEngine();
  ref.onDispose(() => engine.dispose());
  return engine;
});

/// Provider for undo availability — triggers rebuilds when checked.
final canUndoProvider = Provider<bool>((ref) {
  final engine = ref.watch(strokeEngineProvider);
  return engine.canUndo;
});

/// Provider for redo availability.
final canRedoProvider = Provider<bool>((ref) {
  final engine = ref.watch(strokeEngineProvider);
  return engine.canRedo;
});

/// Provider for total stroke count.
final strokeCountProvider = Provider<int>((ref) {
  final engine = ref.watch(strokeEngineProvider);
  return engine.strokeCount;
});
