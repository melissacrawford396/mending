import 'body_area.dart';
import 'movement_type.dart';
import 'profile.dart';

/// The id of the profile that already existed. A missing user on an old row
/// means this same profile.
const currentUser = melissaProfileId;

const _keep = Object();

/// A person's row for one movement. Empty overrides keep the type defaults.
class MyExercise {
  const MyExercise({
    required this.user,
    required this.movementId,
    this.setsOverride,
    this.repsOverride,
    this.frequencyOverride,
    this.perDayOverride,
    this.gapHoursOverride,
    this.restOverride,
    this.timedOverride,
    required this.starred,
    this.passed = false,
    this.hidden = false,
    this.areaOverride,
  });

  factory MyExercise.from(
    MovementType movement, {
    String user = currentUser,
    bool starred = false,
  }) {
    return MyExercise(user: user, movementId: movement.id, starred: starred);
  }

  final String user;
  final String movementId;
  final int? setsOverride;
  final int? repsOverride;
  final int? frequencyOverride;
  final int? perDayOverride;
  final int? gapHoursOverride;

  /// Seconds.
  final int? restOverride;

  /// Empty keeps the movement's timed default. False counts reps.
  final bool? timedOverride;
  final bool starred;

  /// The person does not want this exercise. Never set with [starred].
  final bool passed;

  /// Kept in the lists, grey, and after every exercise that is not hidden.
  final bool hidden;

  /// Empty keeps the movement's catalog body part.
  final BodyArea? areaOverride;

  /// Overrides left out keep their value. Pass null to clear one.
  MyExercise copyWith({
    bool? starred,
    Object? setsOverride = _keep,
    Object? repsOverride = _keep,
    Object? frequencyOverride = _keep,
    Object? perDayOverride = _keep,
    Object? gapHoursOverride = _keep,
    Object? restOverride = _keep,
    Object? timedOverride = _keep,
    bool? passed,
    bool? hidden,
    Object? areaOverride = _keep,
  }) {
    int? pick(Object? next, int? current) =>
        identical(next, _keep) ? current : next as int?;
    bool? pickBool(Object? next, bool? current) =>
        identical(next, _keep) ? current : next as bool?;
    BodyArea? pickArea(Object? next, BodyArea? current) =>
        identical(next, _keep) ? current : next as BodyArea?;
    return MyExercise(
      user: user,
      movementId: movementId,
      setsOverride: pick(setsOverride, this.setsOverride),
      repsOverride: pick(repsOverride, this.repsOverride),
      frequencyOverride: pick(frequencyOverride, this.frequencyOverride),
      perDayOverride: pick(perDayOverride, this.perDayOverride),
      gapHoursOverride: pick(gapHoursOverride, this.gapHoursOverride),
      restOverride: pick(restOverride, this.restOverride),
      timedOverride: pickBool(timedOverride, this.timedOverride),
      starred: starred ?? this.starred,
      passed: passed ?? this.passed,
      hidden: hidden ?? this.hidden,
      areaOverride: pickArea(areaOverride, this.areaOverride),
    );
  }

  Map<String, dynamic> toJson() => {
    'user': user,
    'movementId': movementId,
    'setsOverride': setsOverride,
    'repsOverride': repsOverride,
    'frequencyOverride': frequencyOverride,
    'perDayOverride': perDayOverride,
    'gapHoursOverride': gapHoursOverride,
    'restOverride': restOverride,
    'timedOverride': timedOverride,
    'starred': starred,
    'passed': passed,
    'hidden': hidden,
    'areaOverride': areaOverride?.name,
  };

  factory MyExercise.fromJson(Map<String, dynamic> json) {
    return MyExercise(
      user: json['user'] as String? ?? currentUser,
      movementId: json['movementId'] as String,
      setsOverride: json['setsOverride'] as int?,
      repsOverride: json['repsOverride'] as int?,
      frequencyOverride:
          (json['frequencyOverride'] ?? json['cooldownOverride']) as int?,
      perDayOverride: json['perDayOverride'] as int?,
      gapHoursOverride: json['gapHoursOverride'] as int?,
      restOverride: json['restOverride'] as int?,
      timedOverride: json['timedOverride'] as bool?,
      starred: json['starred'] as bool? ?? false,
      passed: json['passed'] as bool? ?? false,
      hidden: json['hidden'] as bool? ?? false,
      areaOverride: json['areaOverride'] == null
          ? null
          : BodyArea.parse(json['areaOverride'] as String),
    );
  }
}
