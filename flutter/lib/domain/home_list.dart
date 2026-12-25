import 'home_tab.dart';
import 'readiness.dart';
import 'routine.dart';

/// One of the open profile's routines, with whether it is due.
class HomeRoutine {
  const HomeRoutine({required this.routine, required this.status});

  final Routine routine;
  final ExerciseStatus status;
}

/// Routines on one Home tab, in saved order. Waiting routines stay in that
/// order with the ready ones.
class HomeListPlan {
  const HomeListPlan({required this.rows});

  final List<HomeRoutine> rows;
}

/// Routines on [tabId], in saved order. An unknown tab id uses the first tab.
HomeListPlan homeListPlan({
  required List<Routine> routines,
  required List<HomeTab> tabs,
  required String tabId,
  required DateTime now,
}) {
  final known = {for (final tab in tabs) tab.id};
  final fallback = tabs.isEmpty ? homeTabMainId : tabs.first.id;
  final open = known.contains(tabId) ? tabId : fallback;
  final rows = <HomeRoutine>[];
  for (final routine in routines) {
    final kind = known.contains(routine.kind) ? routine.kind : fallback;
    if (kind != open) continue;
    rows.add(
      HomeRoutine(
        routine: routine,
        status: exerciseStatus(
          now: now,
          completedTimes: routine.playedAt,
          frequency: routine.frequency,
        ),
      ),
    );
  }
  return HomeListPlan(rows: rows);
}

/// Where a drop lands in one Home tab. [visible] is the row under the pointer.
int homeDropIndex({
  required List<Routine> group,
  required List<Routine> shown,
  required List<Routine> source,
  required bool cap,
  required int visible,
}) {
  int atId(String id) {
    final at = group.indexWhere((routine) => routine.id == id);
    return at < 0 ? group.length : at;
  }

  if (visible < shown.length) return atId(shown[visible].id);
  if (cap) {
    for (final routine in source) {
      if (!shown.any((row) => row.id == routine.id)) {
        return atId(routine.id);
      }
    }
    return group.length;
  }
  if (shown.isEmpty) return group.length;
  final at = atId(shown.last.id);
  return at >= group.length ? group.length : at + 1;
}
