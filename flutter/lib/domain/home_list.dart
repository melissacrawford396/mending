import 'readiness.dart';
import 'routine.dart';

/// One of the open profile's routines, with whether it is due.
class HomeRoutine {
  const HomeRoutine({required this.routine, required this.status});

  final Routine routine;
  final ExerciseStatus status;
}

/// Ready, waiting, warmup, and cooldown buckets for the open profile.
class HomeListPlan {
  const HomeListPlan({
    required this.ready,
    required this.waiting,
    required this.warmups,
    required this.cooldowns,
  });

  final List<HomeRoutine> ready;
  final List<HomeRoutine> waiting;
  final List<HomeRoutine> warmups;
  final List<HomeRoutine> cooldowns;
}

/// Bucket [routines] the way Home shows them. Waiting is oldest play last.
HomeListPlan homeListPlan({
  required List<Routine> routines,
  required DateTime now,
}) {
  final ready = <HomeRoutine>[];
  final waiting = <HomeRoutine>[];
  final warmups = <HomeRoutine>[];
  final cooldowns = <HomeRoutine>[];
  for (final routine in routines) {
    final status = exerciseStatus(
      now: now,
      completedTimes: routine.playedAt,
      frequency: routine.frequency,
    );
    final row = HomeRoutine(routine: routine, status: status);
    switch (routine.kind) {
      case RoutineKind.main:
        if (status.ready) {
          ready.add(row);
        } else {
          waiting.add(row);
        }
      case RoutineKind.warmup:
        warmups.add(row);
      case RoutineKind.cooldown:
        cooldowns.add(row);
    }
  }
  waiting.sort(
    (a, b) => a.routine.playedAt.last.compareTo(b.routine.playedAt.last),
  );
  return HomeListPlan(
    ready: ready,
    waiting: waiting,
    warmups: warmups,
    cooldowns: cooldowns,
  );
}

/// Where a drop lands in one Home section. [visible] is the row under the pointer.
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
