import 'body_area.dart';
import 'movement_type.dart';

/// Sort keys for the exercise picker. The first selected key is the main
/// order. Later keys break ties.
enum ExerciseOrder {
  alphabetical,
  bodyPart,
  recentlyDone,
  leastRecently,
  starred,
}

/// [order] empty keeps starred movements first, then catalog order.
///
/// [latest] is the last time that movement was done. Null has never been done,
/// which counts as the least recent.
List<MovementType> orderedMovements({
  required List<MovementType> movements,
  required List<ExerciseOrder> order,
  required int Function(String id) catalogIndex,
  required bool Function(String id) starred,
  required DateTime? Function(String id) latest,
  BodyArea Function(MovementType movement)? areaOf,
}) {
  final sorted = List<MovementType>.of(movements);
  sorted.sort((a, b) {
    if (order.isEmpty) {
      final byStar = _starRank(starred, a).compareTo(_starRank(starred, b));
      if (byStar != 0) return byStar;
      return catalogIndex(a.id).compareTo(catalogIndex(b.id));
    }
    for (final key in order) {
      final compared = switch (key) {
        ExerciseOrder.alphabetical => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
        ExerciseOrder.bodyPart => (areaOf?.call(a) ?? a.area).index.compareTo(
          (areaOf?.call(b) ?? b.area).index,
        ),
        ExerciseOrder.recentlyDone => _byRecent(latest, b, a),
        ExerciseOrder.leastRecently => _byRecent(latest, a, b),
        ExerciseOrder.starred => _starRank(
          starred,
          a,
        ).compareTo(_starRank(starred, b)),
      };
      if (compared != 0) return compared;
    }
    return catalogIndex(a.id).compareTo(catalogIndex(b.id));
  });
  return sorted;
}

/// [hidden] rows keep their relative order and sit after the rest.
List<MovementType> withHiddenLast(
  List<MovementType> movements,
  bool Function(String id) hidden,
) {
  final shown = <MovementType>[];
  final sunk = <MovementType>[];
  for (final movement in movements) {
    if (hidden(movement.id)) {
      sunk.add(movement);
    } else {
      shown.add(movement);
    }
  }
  return [...shown, ...sunk];
}

int _starRank(bool Function(String id) starred, MovementType movement) {
  return starred(movement.id) ? 0 : 1;
}

/// Earlier completions sort first. A movement that was never done is earlier
/// than every logged one.
int _byRecent(
  DateTime? Function(String id) latest,
  MovementType a,
  MovementType b,
) {
  final at = latest(a.id);
  final bt = latest(b.id);
  if (at == null && bt == null) return 0;
  if (at == null) return -1;
  if (bt == null) return 1;
  return at.compareTo(bt);
}
