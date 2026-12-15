import '../data/catalog.dart';
import 'effective.dart';
import 'my_exercise.dart';

/// One line per movement: the sets and reps in use, in catalog order.
///
/// Paste this back to update the coded defaults. An override wins. A movement
/// you have not changed shows its current default.
String exerciseSettingsExport(
  MovementCatalog catalog,
  List<MyExercise> exercises, {
  String user = currentUser,
}) {
  final lines = <String>[];
  for (final movement in catalog.movements) {
    final row = _rowFor(exercises, movement.id, user);
    final sets = effectiveSets(movement, row);
    final reps = effectiveReps(movement, row);
    final setLabel = sets == 1 ? '1 set' : '$sets sets';
    final count = effectiveTimed(movement, row)
        ? restLabel(reps)
        : (reps == 1 ? '1 rep' : '$reps reps');
    lines.add('${movement.name} (${movement.id}): $setLabel, $count');
  }
  return lines.join('\n');
}

MyExercise? _rowFor(List<MyExercise> exercises, String id, String user) {
  for (final exercise in exercises) {
    if (exercise.user == user && exercise.movementId == id) {
      return exercise;
    }
  }
  return null;
}
