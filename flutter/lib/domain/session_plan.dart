import 'effective.dart';
import 'movement_type.dart';
import 'my_exercise.dart';
import 'routine.dart';

/// A finished exercise inside a routine. The page pops this instead of a
/// celebration. Cancelling pops nothing.
class SessionStepResult {
  const SessionStepResult({
    required this.movementId,
    required this.movementName,
    required this.setReps,
  });

  final String movementId;
  final String movementName;
  final List<int> setReps;
}

/// One exercise or rest in a run. [count] is the reps or hold seconds to log.
/// A rest has no movement.
class SessionPlanStep {
  const SessionPlanStep.exercise({
    required this.movement,
    required this.count,
    required this.timed,
    required this.setNumber,
    required this.setCount,
    this.round = 0,
    this.roundCount = 1,
    this.side,
    this.slotId,
    this.playedSide,
    this.weight,
  }) : restSeconds = 0;

  const SessionPlanStep.rest(
    this.restSeconds, {
    this.round = 0,
    this.roundCount = 1,
    this.slotId,
  }) : movement = null,
       count = 0,
       timed = false,
       setNumber = 1,
       setCount = 1,
       side = null,
       playedSide = null,
       weight = null;

  final MovementType? movement;
  final int count;
  final bool timed;
  final int restSeconds;
  final int setNumber;
  final int setCount;

  /// The routine slot this page came from, when the run is a routine.
  final String? slotId;

  /// Which time through a routine this step belongs to, starting at 0.
  final int round;
  final int roundCount;

  /// "Left side" or "Right side" when this page is one side of a slot.
  final String? side;

  /// The slot side to save. Empty when the slot has no side.
  final SlotSide? playedSide;

  /// Kilograms from the slot. Empty means none.
  final double? weight;

  bool get isRest => movement == null;
}

/// One page for a slot. Left and right name the corner. Both and a missing
/// side do not.
List<String?> slotPages(SlotSide? side) {
  return switch (side) {
    SlotSide.left => const ['Left side'],
    SlotSide.right => const ['Right side'],
    SlotSide.both || null => const [null],
  };
}

/// Walks a routine. Each slot is one page, or one page per set. Left and
/// right label a corner. Each page uses that slot's count.
List<SessionPlanStep> routinePlaySteps({
  required List<RoutineSlot> slots,
  required int rounds,
  required MovementType? Function(String id) movementFor,
  required MyExercise? Function(MovementType movement) exerciseFor,
}) {
  final steps = <SessionPlanStep>[];
  final count = rounds < 1 ? 1 : rounds;
  SessionPlanStep? pendingRest;

  void add(SessionPlanStep step) {
    final rest = pendingRest;
    if (rest != null) {
      steps.add(rest);
      pendingRest = null;
    }
    steps.add(step);
  }

  for (var round = 0; round < count; round++) {
    for (final slot in slots) {
      if (slot.isRest) {
        pendingRest = null;
        add(
          SessionPlanStep.rest(
            slot.restSeconds,
            round: round,
            roundCount: count,
            slotId: slot.id,
          ),
        );
        continue;
      }
      final movement = movementFor(slot.movementId!);
      if (movement == null) continue;
      final exercise = exerciseFor(movement);
      final timed = slot.timed ?? effectiveTimed(movement, exercise);
      final raw = slot.count ?? effectiveReps(movement, exercise);
      final reps = timed ? keptRoutineSlotSeconds(raw) : raw.clamp(1, maxReps);
      final sets = slot.setCount;
      for (var set = 1; set <= sets; set++) {
        for (final side in slotPages(slot.side)) {
          add(
            SessionPlanStep.exercise(
              movement: movement,
              count: reps,
              timed: timed,
              setNumber: set,
              setCount: sets,
              round: round,
              roundCount: count,
              side: side,
              playedSide: slot.side,
              slotId: slot.id,
              weight: slot.weight,
            ),
          );
        }
        if (sets < 2) continue;
        final rest = SessionPlanStep.rest(
          slot.restSeconds,
          round: round,
          roundCount: count,
          slotId: slot.id,
        );
        if (set < sets) {
          add(rest);
        } else {
          pendingRest = rest;
        }
      }
    }
  }
  return steps;
}

/// Seconds a full play takes. Rests and holds count. Reps do not.
/// [rounds] multiplies the whole list. Rest after the last set of the run
/// is left out.
int routineDurationSeconds({
  required List<RoutineSlot> slots,
  required int rounds,
  required MovementType? Function(String id) movementFor,
  required MyExercise? Function(MovementType movement) exerciseFor,
}) {
  var seconds = 0;
  for (final step in routinePlaySteps(
    slots: slots,
    rounds: rounds,
    movementFor: movementFor,
    exerciseFor: exerciseFor,
  )) {
    if (step.isRest) {
      seconds += step.restSeconds;
      continue;
    }
    if (step.timed) seconds += step.count;
  }
  return seconds;
}
