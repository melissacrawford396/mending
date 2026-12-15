/// Snapshots for undo and redo. A new edit clears redo.
class UndoStack<T> {
  final _undo = <List<T>>[];
  final _redo = <List<T>>[];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void remember(List<T> current) {
    _undo.add(List<T>.of(current));
    _redo.clear();
  }

  List<T>? undo(List<T> current) {
    if (_undo.isEmpty) return null;
    final previous = _undo.removeLast();
    _redo.add(List<T>.of(current));
    return previous;
  }

  List<T>? redo(List<T> current) {
    if (_redo.isEmpty) return null;
    final next = _redo.removeLast();
    _undo.add(List<T>.of(current));
    return next;
  }
}
