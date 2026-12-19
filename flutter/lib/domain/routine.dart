import 'dart:math';

import 'effective.dart';
import 'movement_type.dart';
import 'my_exercise.dart';
import 'profile.dart';
import 'weight_unit.dart';

/// Seconds a new rest slot starts at.
const defaultRestSeconds = 30;

/// Shortest rest the editor will keep.
const minRestSeconds = 0;

/// How far add and remove move a rest.
const restStepSeconds = 15;

var _nextRoutine = 0;

const _keep = Object();

String newRoutineId() {
  _nextRoutine += 1;
  return 'routine-${DateTime.now().microsecondsSinceEpoch}-$_nextRoutine';
}

String newRoutineSlotId() {
  _nextRoutine += 1;
  return 'slot-${DateTime.now().microsecondsSinceEpoch}-$_nextRoutine';
}

/// Which side one routine slot uses. A missing side means none, and is not stored.
enum SlotSide {
  both,
  left,
  right;

  String get label => switch (this) {
    SlotSide.both => 'Both',
    SlotSide.left => 'Left',
    SlotSide.right => 'Right',
  };

  /// "l" or "r" beside a logged time. Both has no letter.
  String? get mark => switch (this) {
    SlotSide.left => 'l',
    SlotSide.right => 'r',
    SlotSide.both => null,
  };

  static SlotSide? parse(Object? value) {
    if (value is! String) return null;
    for (final side in values) {
      if (side.name == value) return side;
    }
    return null;
  }
}

/// Most sets one exercise row will keep.
const maxSlotSets = 99;

/// One step in a routine. An exercise names a movement. A rest only has a time.
class RoutineSlot {
  const RoutineSlot.exercise({
    required this.id,
    required this.movementId,
    this.count,
    this.side,
    this.timed,
    this.weight,
    this.sets = 1,
    this.seconds,
  });

  const RoutineSlot.rest({required this.id, this.seconds = defaultRestSeconds})
    : movementId = null,
      count = null,
      side = null,
      timed = null,
      weight = null,
      sets = 1;

  final String id;
  final String? movementId;

  /// One set, in reps or hold seconds. Empty uses the exercise's own count.
  final int? count;
  final int? seconds;

  /// Both, left, or right. Empty means none, including a rest.
  final SlotSide? side;

  /// Hold for time, or count reps. Empty uses the exercise's own choice.
  final bool? timed;

  /// Kilograms. Negative means assisted. Empty means none, and is not stored.
  final double? weight;

  /// How many times Play repeats this exercise. A rest stays 1.
  final int sets;

  bool get isRest => movementId == null;

  /// Sets Play walks. Below 1 stays 1.
  int get setCount {
    if (isRest) return 1;
    if (sets < 1) return 1;
    if (sets > maxSlotSets) return maxSlotSets;
    return sets;
  }

  int get restSeconds {
    final value = seconds ?? defaultRestSeconds;
    return value < minRestSeconds ? minRestSeconds : value;
  }

  /// Pass null for [side] or [weight] to clear it. Leave either out to keep it.
  RoutineSlot copyWith({
    int? count,
    int? seconds,
    Object? side = _keep,
    bool? timed,
    Object? weight = _keep,
    int? sets,
  }) {
    if (isRest) {
      return RoutineSlot.rest(id: id, seconds: seconds ?? restSeconds);
    }
    return RoutineSlot.exercise(
      id: id,
      movementId: movementId!,
      count: count ?? this.count,
      side: identical(side, _keep) ? this.side : side as SlotSide?,
      timed: timed ?? this.timed,
      weight: identical(weight, _keep) ? this.weight : weight as double?,
      sets: sets ?? this.sets,
      seconds: seconds ?? this.seconds,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    if (movementId != null) 'movementId': movementId,
    if (!isRest && count != null) 'count': count,
    if (!isRest && side != null) 'side': side!.name,
    if (!isRest && timed != null) 'timed': timed,
    if (!isRest && weight != null) 'weight': weight,
    if (!isRest && setCount > 1) 'sets': setCount,
    if (!isRest && setCount > 1) 'restSeconds': restSeconds,
    if (isRest) 'seconds': restSeconds,
  };

  factory RoutineSlot.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final movementId = json['movementId'] as String?;
    if (movementId != null && movementId.isNotEmpty) {
      final count = json['count'] as int?;
      final rawSets = json['sets'] as int? ?? 1;
      final sets = rawSets < 1
          ? 1
          : rawSets > maxSlotSets
          ? maxSlotSets
          : rawSets;
      final rest = json['restSeconds'] as int?;
      return RoutineSlot.exercise(
        id: id,
        movementId: movementId,
        count: count != null && count >= 0 ? count : null,
        side: SlotSide.parse(json['side']),
        timed: json['timed'] as bool?,
        weight: weightFromJson(json['weight']),
        sets: sets,
        seconds: sets < 2
            ? null
            : rest == null
            ? defaultRestSeconds
            : rest < minRestSeconds
            ? minRestSeconds
            : rest,
      );
    }
    final seconds = json['seconds'] as int? ?? defaultRestSeconds;
    return RoutineSlot.rest(
      id: id,
      seconds: seconds < minRestSeconds ? minRestSeconds : seconds,
    );
  }
}

/// Where a routine sits on Home. Missing saved data stays [RoutineKind.main].
enum RoutineKind {
  main,
  warmup,
  cooldown;

  String get label => switch (this) {
    RoutineKind.main => 'Main',
    RoutineKind.warmup => 'Warmup',
    RoutineKind.cooldown => 'Cooldown',
  };

  static RoutineKind parse(Object? value) {
    if (value is! String) return RoutineKind.main;
    for (final kind in values) {
      if (kind.name == value) return kind;
    }
    return RoutineKind.main;
  }
}

/// The length shown under a slot. A rest keeps its own seconds. An exercise
/// shows its saved count, or the exercise's own hold or reps.
String routineSlotLength(
  RoutineSlot slot,
  MovementType? movement,
  MyExercise? exercise,
) {
  if (slot.isRest) return '${slot.restSeconds}s';
  if (movement == null) return '';
  final count = slot.count ?? effectiveReps(movement, exercise);
  if (slot.timed ?? effectiveTimed(movement, exercise)) return restLabel(count);
  return count == 1 ? '1 rep' : '$count reps';
}

/// A named playlist of exercises and rests. [sets] is how many times Play
/// walks the whole list.
class Routine {
  const Routine({
    required this.id,
    required this.name,
    this.profileId = melissaProfileId,
    this.sets = 1,
    this.kind = RoutineKind.main,
    this.frequencyDays = 1,
    this.frequencyPerDay = 1,
    this.slots = const [],
    this.playedAt = const [],
  });

  final String id;
  final String name;

  /// Who this playlist belongs to. A missing id on an old save is Melissa.
  final String profileId;
  final int sets;
  final RoutineKind kind;

  /// How many days between repeats. 1 with [frequencyPerDay] of 1 is every day.
  final int frequencyDays;

  /// Repeats on the same day. Above 1, [frequencyDays] stays 1.
  final int frequencyPerDay;

  /// How often this routine is due. Several times a day waits one day.
  Frequency get frequency => Frequency(
    days: frequencyPerDay > 1 ? 1 : frequencyDays,
    perDay: frequencyPerDay,
  );
  final List<RoutineSlot> slots;

  /// Each time this routine was saved as finished, oldest first.
  final List<DateTime> playedAt;

  Routine copyWith({
    String? name,
    String? profileId,
    int? sets,
    RoutineKind? kind,
    int? frequencyDays,
    int? frequencyPerDay,
    List<RoutineSlot>? slots,
    List<DateTime>? playedAt,
  }) {
    return Routine(
      id: id,
      name: name ?? this.name,
      profileId: profileId ?? this.profileId,
      sets: sets ?? this.sets,
      kind: kind ?? this.kind,
      frequencyDays: frequencyDays ?? this.frequencyDays,
      frequencyPerDay: frequencyPerDay ?? this.frequencyPerDay,
      slots: slots ?? this.slots,
      playedAt: playedAt ?? this.playedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'profileId': profileId,
    'sets': sets,
    'kind': kind.name,
    'frequencyDays': frequencyDays,
    'frequencyPerDay': frequencyPerDay,
    'playedAt': [for (final time in playedAt) time.toUtc().toIso8601String()],
    'slots': [for (final slot in slots) slot.toJson()],
  };

  factory Routine.fromJson(Map<String, dynamic> json) {
    final slots = <RoutineSlot>[];
    for (final row in json['slots'] as List? ?? const []) {
      if (row is! Map<String, dynamic>) continue;
      try {
        slots.add(RoutineSlot.fromJson(row));
      } on Object {
        continue;
      }
    }
    final sets = json['sets'] as int? ?? 1;
    final perDay =
        (json['frequencyPerDay'] ?? json['cooldownPerDay']) as int? ?? 1;
    final days = (json['frequencyDays'] ?? json['cooldownDays']) as int? ?? 1;
    final playedAt = <DateTime>[];
    for (final item in json['playedAt'] as List? ?? const []) {
      if (item is! String) continue;
      try {
        playedAt.add(DateTime.parse(item));
      } on Object {
        continue;
      }
    }
    return Routine(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Routine',
      profileId: json['profileId'] as String? ?? melissaProfileId,
      sets: sets < 1 ? 1 : sets,
      kind: RoutineKind.parse(json['kind']),
      frequencyPerDay: perDay < 1 ? 1 : perDay,
      frequencyDays: days < 1 ? 1 : days,
      slots: slots,
      playedAt: playedAt,
    );
  }
}

const routineAdjectives = [
  'Sleepy',
  'Wobbly',
  'Gentle',
  'Quiet',
  'Breezy',
  'Lucky',
  'Drowsy',
  'Nimble',
  'Soft',
  'Sunny',
  'Mellow',
  'Fuzzy',
];

const routineNouns = [
  'Teapot',
  'Pebble',
  'Hippo',
  'Noodle',
  'Cloud',
  'Moth',
  'Kettle',
  'Otter',
  'Spoon',
  'Puddle',
  'Lantern',
  'Biscuit',
];

/// An unused "Sleepy Teapot" style name. A number is added once every pair is taken.
String nextRoutineName(Iterable<String> taken, {Random? random}) {
  final used = taken.toSet();
  final options = [
    for (final adjective in routineAdjectives)
      for (final noun in routineNouns) '$adjective $noun',
  ]..shuffle(random ?? Random());
  for (final name in options) {
    if (!used.contains(name)) return name;
  }
  var n = 2;
  while (used.contains('Gentle Pebble $n')) {
    n++;
  }
  return 'Gentle Pebble $n';
}

/// A copy of [name]. The first free "Name 2", "Name 3", and so on.
String copiedRoutineName(String name, Iterable<String> taken) {
  final used = taken.toSet();
  var n = 2;
  while (used.contains('$name $n')) {
    n++;
  }
  return '$name $n';
}

/// The seeded playlist that replaced the hip-circuit movement.
const hipCircuitRoutineId = 'routine-hip-circuit';

const hipCircuitMovementIds = [
  'fire-hydrant',
  'knee-circle',
  'reverse-circle',
  'kick-back',
];

/// Right side through the four moves, then the left side. Slot ids stay
/// stable on the seeded routine. [freshIds] is for a one-time expansion of
/// an old hip-circuit slot, so those ids do not collide with the seed.
List<RoutineSlot> hipCircuitSlots({bool freshIds = false}) {
  return [
    for (final side in [SlotSide.right, SlotSide.left])
      for (final movementId in hipCircuitMovementIds)
        RoutineSlot.exercise(
          id: freshIds ? newRoutineSlotId() : 'hip-$movementId-${side.name}',
          movementId: movementId,
          side: side,
        ),
  ];
}

/// One walk of the hip moves, every day, with no rest between them.
///
/// Counts stay empty so a hip circuit already saved keeps its own length.
/// A new profile uses [starterHipCircuit], which holds each step for 30 seconds.
Routine hipCircuitRoutine() {
  return Routine(
    id: hipCircuitRoutineId,
    name: 'Hip circuit',
    profileId: melissaProfileId,
    slots: hipCircuitSlots(),
  );
}

/// The four core moves, in order, with no side.
const absOfSteelMovementIds = [
  'high-plank',
  'forearm-plank',
  'dead-bug',
  'leg-raises',
];

/// Hip circuit for a new profile: one round, each step a 30 second hold.
Routine starterHipCircuit(String profileId) {
  return Routine(
    id: newRoutineId(),
    name: 'Hip circuit',
    profileId: profileId,
    sets: 1,
    slots: [
      for (final slot in hipCircuitSlots(freshIds: true))
        slot.copyWith(count: 30, timed: true),
    ],
  );
}

/// Abs of steel for a new profile: one round, each step a 30 second hold.
Routine starterAbsOfSteel(String profileId) {
  return Routine(
    id: newRoutineId(),
    name: 'Abs of steel',
    profileId: profileId,
    sets: 1,
    slots: [
      for (final movementId in absOfSteelMovementIds)
        RoutineSlot.exercise(
          id: newRoutineSlotId(),
          movementId: movementId,
          count: 30,
          timed: true,
        ),
    ],
  );
}

/// The same exercise or rest with a new id.
RoutineSlot copiedSlot(RoutineSlot slot) {
  if (slot.isRest) {
    return RoutineSlot.rest(id: newRoutineSlotId(), seconds: slot.restSeconds);
  }
  return RoutineSlot.exercise(
    id: newRoutineSlotId(),
    movementId: slot.movementId!,
    count: slot.count,
    side: slot.side,
    timed: slot.timed,
    weight: slot.weight,
    sets: slot.setCount,
    seconds: slot.setCount > 1 ? slot.restSeconds : slot.seconds,
  );
}

/// Moves [movingIds] as one block so the block starts at [overIndex] in the
/// original list. [overIndex] past the end puts the block last. The block
/// keeps the order those ids already have.
List<T> placeBlock<T>(
  List<T> rows,
  List<String> movingIds,
  int overIndex,
  String Function(T row) idOf,
) {
  if (movingIds.isEmpty) return List.of(rows);
  final movingSet = movingIds.toSet();
  final moving = <T>[];
  for (final id in movingIds) {
    for (final row in rows) {
      if (idOf(row) == id) moving.add(row);
    }
  }
  if (moving.isEmpty) return List.of(rows);
  var insertAt = 0;
  final end = overIndex < 0 ? 0 : overIndex;
  for (var i = 0; i < rows.length && i < end; i++) {
    if (!movingSet.contains(idOf(rows[i]))) insertAt++;
  }
  final rest = [
    for (final row in rows)
      if (!movingSet.contains(idOf(row))) row,
  ];
  final at = insertAt.clamp(0, rest.length);
  return [...rest.take(at), ...moving, ...rest.skip(at)];
}

/// Moves routine slots with [placeBlock].
List<RoutineSlot> placeSlots(
  List<RoutineSlot> slots,
  List<String> movingIds,
  int overIndex,
) {
  return placeBlock(slots, movingIds, overIndex, (slot) => slot.id);
}

/// Moves [id] into [kind] so it sits at [overIndex] in that kind's order.
///
/// [overIndex] counts the kind's order before the move, the same way
/// [placeSlots] counts a row. The kind's length puts the routine last.
/// Every other routine keeps its relative order. An unknown id is left as is.
List<Routine> placeRoutine(
  List<Routine> routines,
  String id,
  RoutineKind kind,
  int overIndex,
) {
  Routine? current;
  for (final routine in routines) {
    if (routine.id == id) {
      current = routine;
      break;
    }
  }
  if (current == null) return routines;

  final kindList = [
    for (final routine in routines)
      if (routine.kind == kind) routine,
  ];
  var insertAt = 0;
  final end = overIndex < 0 ? 0 : overIndex;
  for (var i = 0; i < kindList.length && i < end; i++) {
    if (kindList[i].id != id) insertAt++;
  }

  final moved = current.kind == kind ? current : current.copyWith(kind: kind);
  final others = [
    for (final routine in routines)
      if (routine.id != id) routine,
  ];
  var seen = 0;
  var inserted = false;
  final next = <Routine>[];
  for (final routine in others) {
    if (!inserted && routine.kind == kind && seen == insertAt) {
      next.add(moved);
      inserted = true;
    }
    next.add(routine);
    if (routine.kind == kind) {
      seen++;
      if (!inserted && seen == insertAt) {
        next.add(moved);
        inserted = true;
      }
    }
  }
  if (!inserted) next.add(moved);
  return next;
}
