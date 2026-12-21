/// One look of the routine editor. Place is a mode of the same visit.
class RoutineEditConfig {
  const RoutineEditConfig({required this.placing});

  /// Grey the rows and put insert boxes in every gap.
  final bool placing;
}

/// Editing slots, Play, and Add exercise.
const routineEditConfig = RoutineEditConfig(placing: false);

/// After Add, the pending rows wait for a gap, Apply, or At the bottom.
const routinePlaceConfig = RoutineEditConfig(placing: true);
