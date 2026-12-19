import 'body_area.dart';
import 'movement_type.dart';
import 'my_exercise.dart';

const maxSets = 10;
const maxReps = 50;
const maxRestSeconds = 300;

/// Shortest and longest hold, and the step on a timed movement.
const minHoldSeconds = 5;
const maxHoldSeconds = 300;
const holdStepSeconds = 5;

/// Shortest hold or rest a routine slot will keep.
const minRoutineSlotSeconds = 0;

/// Most minutes the slot editor will type.
const maxRoutineSlotMinutes = 999;

/// Seconds in [maxRoutineSlotMinutes]. Typed seconds can go past this.
const maxRoutineSlotSeconds = maxRoutineSlotMinutes * 60;

/// A saved slot length, never below [minRoutineSlotSeconds].
int keptRoutineSlotSeconds(int seconds) =>
    seconds < minRoutineSlotSeconds ? minRoutineSlotSeconds : seconds;

/// Stepper ceiling for a slot. A typed length above [maxRoutineSlotSeconds]
/// stays as the ceiling so plus and minus do not cut it back.
int routineSlotSecondsMax(int current) =>
    current > maxRoutineSlotSeconds ? current : maxRoutineSlotSeconds;

/// Longest gap between repeats on the same day.
const maxSameDayGapHours = 12;

/// Longest gap the stepper allows. Same-day repeats stop at
/// [maxSameDayGapHours]. Every N days can run 12 hours past its default.
int maxGapHoursFor(int days, int perDay) =>
    perDay > 1 ? maxSameDayGapHours : (days - 1) * 24 + 18 + maxSameDayGapHours;

/// Most frequent step on the Frequency scale.
const maxPerDay = 3;

/// Least frequent step on the Frequency scale.
const maxFrequencyDays = 7;

/// How often a movement can repeat. With [perDay] above 1, [days] is 1.
class Frequency {
  /// Without [gapHours], twice a day waits 8 hours and three times a day waits
  /// 4. Every N days waits (N - 1) × 24 hours plus 18, counted from the last
  /// completion.
  const Frequency({this.days = 1, this.perDay = 1, int? gapHours})
    : gapHours =
          gapHours ??
          (perDay > 2
              ? 4
              : perDay > 1
              ? 8
              : (days - 1) * 24 + 18);

  /// Step [step] on the Frequency scale. 0 is [maxPerDay] times a day and
  /// [lastStep] is every [maxFrequencyDays] days.
  factory Frequency.atStep(int step) {
    final s = step.clamp(0, lastStep);
    if (s < maxPerDay - 1) return Frequency(perDay: maxPerDay - s);
    return Frequency(days: s - (maxPerDay - 1) + 1);
  }

  static const lastStep = maxPerDay - 1 + maxFrequencyDays - 1;

  final int days;
  final int perDay;
  final int gapHours;

  int get step => perDay > 1 ? maxPerDay - perDay : maxPerDay - 2 + days;

  /// "3x a day", "every day", or "every 2 days".
  String get frequency {
    if (perDay > 1) return '${perDay}x a day';
    return days == 1 ? 'every day' : 'every $days days';
  }

  String get label => perDay > 1 ? '$frequency, $gapHours h apart' : frequency;

  @override
  bool operator ==(Object other) =>
      other is Frequency &&
      other.days == days &&
      other.perDay == perDay &&
      other.gapHours == gapHours;

  @override
  int get hashCode => Object.hash(days, perDay, gapHours);
}

/// Catalog body part, unless this person picked another.
BodyArea effectiveArea(MovementType type, MyExercise? exercise) =>
    exercise?.areaOverride ?? type.area;

/// The movement default, unless this exercise chose time or counts.
bool effectiveTimed(MovementType type, MyExercise? exercise) =>
    exercise?.timedOverride ?? type.timed;

int effectiveReps(MovementType type, MyExercise? exercise) {
  final value = exercise?.repsOverride ?? type.defaultReps;
  if (effectiveTimed(type, exercise)) {
    return value.clamp(minHoldSeconds, maxHoldSeconds);
  }
  return value.clamp(1, maxReps);
}

Frequency effectiveFrequency(MovementType type, MyExercise? exercise) {
  final perDay = (exercise?.perDayOverride ?? type.defaultPerDay).clamp(
    1,
    maxPerDay,
  );
  final days = (exercise?.frequencyOverride ?? type.defaultFrequency).clamp(
    1,
    maxFrequencyDays,
  );
  return Frequency(
    days: perDay > 1 ? 1 : days,
    perDay: perDay,
    gapHours: exercise?.gapHoursOverride?.clamp(
      1,
      maxGapHoursFor(days, perDay),
    ),
  );
}

/// Seconds from `90` or `1:30`. Empty text and anything else is null.
int? parseSlotTime(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final clock = RegExp(r'^(\d+):(\d{1,2})$').firstMatch(text);
  if (clock != null) {
    final minutes = int.parse(clock.group(1)!);
    final seconds = int.parse(clock.group(2)!);
    if (seconds >= 60) return null;
    return minutes * 60 + seconds;
  }
  return int.tryParse(text);
}

/// "30 s", "1 min", or "1 min 30 s".
String restLabel(int seconds) {
  if (seconds < 60) return '$seconds s';
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return rest == 0 ? '$minutes min' : '$minutes min $rest s';
}
