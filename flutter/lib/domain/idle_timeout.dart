/// Ask after a short step has run this long.
const idleShortLimit = Duration(minutes: 20);

/// Extra time past a long hold or rest before asking.
const idleLongExtra = Duration(minutes: 60);

/// A hold or rest this long uses [idleLongExtra] past its target.
const idleLongTargetSeconds = 10 * 60;

/// Seconds on the still-exercising countdown.
const idleCountdownSeconds = 60;

/// Seconds that decide the idle window. Rest uses its length. A hold uses
/// its target. Reps have no duration target.
int idleTargetSeconds({
  required bool resting,
  required bool timed,
  required int restSeconds,
  required int target,
}) {
  if (resting) return restSeconds;
  if (timed) return target;
  return 0;
}

/// True when this step waits until 60 minutes past its target.
bool idleUsesLongTarget(int targetSeconds) =>
    targetSeconds >= idleLongTargetSeconds;

/// How long after [idleFrom] to ask again.
Duration idleRepeatWindow(int targetSeconds) {
  return idleUsesLongTarget(targetSeconds) ? idleLongExtra : idleShortLimit;
}

/// Elapsed time on this step when the still-exercising prompt should open.
Duration idlePromptAt({
  required int targetSeconds,
  required Duration idleFrom,
}) {
  if (idleFrom > Duration.zero) {
    return idleFrom + idleRepeatWindow(targetSeconds);
  }
  if (idleUsesLongTarget(targetSeconds)) {
    return Duration(seconds: targetSeconds) + idleLongExtra;
  }
  return idleShortLimit;
}

/// Seconds left on the countdown, from 60 down to 0.
int idleCountdownLeft(Duration elapsed) {
  final left = idleCountdownSeconds - elapsed.inSeconds;
  if (left < 0) return 0;
  if (left > idleCountdownSeconds) return idleCountdownSeconds;
  return left;
}
