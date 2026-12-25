/// One step of a session. Rest uses the same page with Rest in the clip space.
class SessionStepConfig {
  const SessionStepConfig({required this.resting});

  final bool resting;
}

/// A hold, reps, or timed set.
const sessionExerciseConfig = SessionStepConfig(resting: false);

/// Rest between sets or a rest slot.
const sessionRestConfig = SessionStepConfig(resting: true);
