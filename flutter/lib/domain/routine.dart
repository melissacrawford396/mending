import 'dart:math';

/// Seconds a new rest slot starts at.
const defaultRestSeconds = 30;

/// Shortest rest the editor will keep.
const minRestSeconds = 15;

/// How far add and remove move a rest.
const restStepSeconds = 15;

var _nextRoutine = 0;

String newRoutineId() {
  _nextRoutine += 1;
  return 'routine-${DateTime.now().microsecondsSinceEpoch}-$_nextRoutine';
}

String newRoutineSlotId() {
  _nextRoutine += 1;
  return 'slot-${DateTime.now().microsecondsSinceEpoch}-$_nextRoutine';
}

/// One step in a routine. An exercise names a movement. A rest only has a time.
class RoutineSlot {
  const RoutineSlot.exercise({
    required this.id,
    required this.movementId,
    this.count,
  }) : seconds = null;

  const RoutineSlot.rest({required this.id, this.seconds = defaultRestSeconds})
    : movementId = null,
      count = null;

  final String id;
  final String? movementId;

  /// One set, in reps or hold seconds. Empty uses the exercise's own count.
  final int? count;
  final int? seconds;

  bool get isRest => movementId == null;

  int get restSeconds {
    final value = seconds ?? defaultRestSeconds;
    return value < minRestSeconds ? minRestSeconds : value;
  }

  RoutineSlot copyWith({int? count, int? seconds}) {
    if (isRest) {
      return RoutineSlot.rest(id: id, seconds: seconds ?? restSeconds);
    }
    return RoutineSlot.exercise(
      id: id,
      movementId: movementId!,
      count: count ?? this.count,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    if (movementId != null) 'movementId': movementId,
    if (!isRest && count != null) 'count': count,
    if (isRest) 'seconds': restSeconds,
  };

  factory RoutineSlot.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final movementId = json['movementId'] as String?;
    if (movementId != null && movementId.isNotEmpty) {
      final count = json['count'] as int?;
      return RoutineSlot.exercise(
        id: id,
        movementId: movementId,
        count: count != null && count > 0 ? count : null,
      );
    }
    final seconds = json['seconds'] as int? ?? defaultRestSeconds;
    return RoutineSlot.rest(
      id: id,
      seconds: seconds < minRestSeconds ? minRestSeconds : seconds,
    );
  }
}

/// A named playlist of exercises and rests. [sets] is how many times Play
/// walks the whole list.
class Routine {
  const Routine({
    required this.id,
    required this.name,
    this.sets = 1,
    this.cooldownDays = 1,
    this.cooldownPerDay = 1,
    this.slots = const [],
    this.playedAt = const [],
  });

  final String id;
  final String name;
  final int sets;

  /// How many days between repeats. 1 with [cooldownPerDay] of 1 is every day.
  final int cooldownDays;

  /// Repeats on the same day. Above 1, [cooldownDays] stays 1.
  final int cooldownPerDay;
  final List<RoutineSlot> slots;

  /// Each time this routine was saved as finished, oldest first.
  final List<DateTime> playedAt;

  Routine copyWith({
    String? name,
    int? sets,
    int? cooldownDays,
    int? cooldownPerDay,
    List<RoutineSlot>? slots,
    List<DateTime>? playedAt,
  }) {
    return Routine(
      id: id,
      name: name ?? this.name,
      sets: sets ?? this.sets,
      cooldownDays: cooldownDays ?? this.cooldownDays,
      cooldownPerDay: cooldownPerDay ?? this.cooldownPerDay,
      slots: slots ?? this.slots,
      playedAt: playedAt ?? this.playedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sets': sets,
    'cooldownDays': cooldownDays,
    'cooldownPerDay': cooldownPerDay,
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
    final perDay = json['cooldownPerDay'] as int? ?? 1;
    final days = json['cooldownDays'] as int? ?? 1;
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
      sets: sets < 1 ? 1 : sets,
      cooldownPerDay: perDay < 1 ? 1 : perDay,
      cooldownDays: days < 1 ? 1 : days,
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

/// Moves [movingIds] as one block so the block starts at [overIndex] in the
/// original list. [overIndex] equal to [slots.length] puts the block last.
/// The block keeps the order those ids already have.
List<RoutineSlot> placeSlots(
  List<RoutineSlot> slots,
  List<String> movingIds,
  int overIndex,
) {
  if (movingIds.isEmpty) return List.of(slots);
  final movingSet = movingIds.toSet();
  final moving = <RoutineSlot>[];
  for (final id in movingIds) {
    for (final slot in slots) {
      if (slot.id == id) moving.add(slot);
    }
  }
  if (moving.isEmpty) return List.of(slots);
  var insertAt = 0;
  final end = overIndex < 0 ? 0 : overIndex;
  for (var i = 0; i < slots.length && i < end; i++) {
    if (!movingSet.contains(slots[i].id)) insertAt++;
  }
  final rest = [
    for (final slot in slots)
      if (!movingSet.contains(slot.id)) slot,
  ];
  final at = insertAt.clamp(0, rest.length);
  return [...rest.take(at), ...moving, ...rest.skip(at)];
}
