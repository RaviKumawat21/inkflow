import 'dart:ui';

/// A QuadTree for efficient spatial indexing of 2D objects.
///
/// Recursively subdivides space into quadrants for O(log N) range queries.
/// Essential for viewport culling — only rendering strokes visible on screen.
///
/// Performance characteristics:
/// - Insert: O(log N) amortized
/// - Query (range): O(log N + k) where k = number of results
/// - Remove: O(N) worst case (could be optimized with item→node mapping)
///
/// Type parameter [T] is the item type stored (e.g., Stroke).
class QuadTree<T> {
  final Rect bounds;
  final int maxDepth;
  final int maxItems;

  late _QuadNode<T> _root;

  QuadTree({
    required this.bounds,
    this.maxDepth = 8,
    this.maxItems = 10,
  }) {
    _root = _QuadNode<T>(bounds, 0, maxDepth, maxItems);
  }

  /// Insert an item with its bounding box.
  void insert(T item, Rect itemBounds) {
    _root.insert(_QuadItem<T>(item, itemBounds));
  }

  /// Remove an item with its bounding box.
  bool remove(T item, Rect itemBounds) {
    return _root.remove(item, itemBounds);
  }

  /// Query all items whose bounding boxes intersect the given rect.
  /// Returns items in insertion order for correct z-ordering.
  List<T> query(Rect queryRect) {
    final results = <T>[];
    _root.query(queryRect, results);
    return results;
  }

  /// Clear all items from the tree.
  void clear() {
    _root = _QuadNode<T>(bounds, 0, maxDepth, maxItems);
  }

  /// Total number of items in the tree.
  int get length => _root.totalItems;
}

/// Internal item wrapper with bounding box.
class _QuadItem<T> {
  final T item;
  final Rect bounds;

  _QuadItem(this.item, this.bounds);
}

/// Internal node of the QuadTree.
class _QuadNode<T> {
  final Rect bounds;
  final int depth;
  final int maxDepth;
  final int maxItems;

  List<_QuadItem<T>>? _items;
  List<_QuadNode<T>>? _children;

  bool get _isLeaf => _children == null;

  _QuadNode(this.bounds, this.depth, this.maxDepth, this.maxItems) {
    _items = [];
  }

  void insert(_QuadItem<T> item) {
    if (!bounds.overlaps(item.bounds)) return;

    if (_isLeaf) {
      _items!.add(item);

      // Subdivide if over capacity and not at max depth
      if (_items!.length > maxItems && depth < maxDepth) {
        _subdivide();
      }
    } else {
      // Insert into children
      for (final child in _children!) {
        if (child.bounds.overlaps(item.bounds)) {
          child.insert(item);
        }
      }
    }
  }

  bool remove(T item, Rect itemBounds) {
    if (!bounds.overlaps(itemBounds)) return false;

    if (_isLeaf) {
      final idx = _items!.indexWhere((qi) => qi.item == item);
      if (idx >= 0) {
        _items!.removeAt(idx);
        return true;
      }
      return false;
    } else {
      bool removed = false;
      for (final child in _children!) {
        if (child.bounds.overlaps(itemBounds)) {
          if (child.remove(item, itemBounds)) {
            removed = true;
          }
        }
      }
      // Try to collapse if children are mostly empty
      if (removed) _tryCollapse();
      return removed;
    }
  }

  void query(Rect queryRect, List<T> results) {
    if (!bounds.overlaps(queryRect)) return;

    if (_isLeaf) {
      for (final item in _items!) {
        if (item.bounds.overlaps(queryRect)) {
          // Avoid duplicates (items spanning multiple nodes)
          if (!results.contains(item.item)) {
            results.add(item.item);
          }
        }
      }
    } else {
      for (final child in _children!) {
        child.query(queryRect, results);
      }
    }
  }

  int get totalItems {
    if (_isLeaf) return _items!.length;
    int count = 0;
    for (final child in _children!) {
      count += child.totalItems;
    }
    return count;
  }

  void _subdivide() {
    final midX = bounds.left + bounds.width / 2;
    final midY = bounds.top + bounds.height / 2;
    final nextDepth = depth + 1;

    _children = [
      _QuadNode(Rect.fromLTRB(bounds.left, bounds.top, midX, midY), nextDepth, maxDepth, maxItems),
      _QuadNode(Rect.fromLTRB(midX, bounds.top, bounds.right, midY), nextDepth, maxDepth, maxItems),
      _QuadNode(Rect.fromLTRB(bounds.left, midY, midX, bounds.bottom), nextDepth, maxDepth, maxItems),
      _QuadNode(Rect.fromLTRB(midX, midY, bounds.right, bounds.bottom), nextDepth, maxDepth, maxItems),
    ];

    // Re-insert existing items into children
    final oldItems = _items!;
    _items = null;

    for (final item in oldItems) {
      for (final child in _children!) {
        if (child.bounds.overlaps(item.bounds)) {
          child.insert(item);
        }
      }
    }
  }

  void _tryCollapse() {
    if (_isLeaf) return;

    int total = 0;
    for (final child in _children!) {
      if (!child._isLeaf) return; // Don't collapse if any child has children
      total += child._items!.length;
    }

    if (total <= maxItems ~/ 2) {
      // Collapse: gather all items back into this node
      _items = [];
      final seen = <T>{};
      for (final child in _children!) {
        for (final item in child._items!) {
          if (seen.add(item.item)) {
            _items!.add(item);
          }
        }
      }
      _children = null;
    }
  }
}
