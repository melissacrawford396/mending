import 'effective.dart';
import 'profile.dart';
import 'routine.dart';
import 'weight_unit.dart';

var _nextCompletion = 0;

/// Stable key for a logged session. Empty until the next load fills it in.
String newCompletionId() {
  _nextCompletion += 1;
  return '${DateTime.now().microsecondsSinceEpoch}-$_nextCompletion';
}

/// How long a deleted session or exercise stays in Trash.
const deletedRetention = Duration(days: 7);

/// One logged session of an exercise.
class Completion {
  Completion({
    this.id = '',
    required this.user,
    required this.movementId,
    required this.completedAt,
    required int sets,
    required int reps,
    List<int>? setReps,
    this.side,
    this.weight,
  }) : reps = reps,
       setReps = List.unmodifiable(setReps ?? List<int>.filled(sets, reps)),
       sets = (setReps ?? List<int>.filled(sets, reps)).length;

  final String id;
  final String user;
  final String movementId;
  final DateTime completedAt;

  /// How many sets were finished. Matches [setReps.length].
  final int sets;

  /// Kept for older rows. [setReps] is the count for each set.
  final int reps;

  /// Reps finished in each set, in order.
  final List<int> setReps;

  /// Both, left, or right. Empty means none, and is left out of the save.
  final SlotSide? side;

  /// Kilograms. Negative means assisted. Empty means none, and is left out.
  final double? weight;

  Completion copyWith({
    String? id,
    DateTime? completedAt,
    int? reps,
    List<int>? setReps,
    Object? weight = _keepWeight,
  }) {
    final nextSetReps = setReps ?? this.setReps;
    return Completion(
      id: id ?? this.id,
      user: user,
      movementId: movementId,
      completedAt: completedAt ?? this.completedAt,
      sets: nextSetReps.length,
      reps: reps ?? this.reps,
      setReps: nextSetReps,
      side: side,
      weight: identical(weight, _keepWeight) ? this.weight : weight as double?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'user': user,
    'movementId': movementId,
    'completedAt': completedAt.toUtc().toIso8601String(),
    'sets': sets,
    'reps': reps,
    'setReps': setReps,
    if (side != null) 'side': side!.name,
    if (weight != null) 'weight': weight,
  };

  factory Completion.fromJson(Map<String, dynamic> json) {
    final sets = json['sets'] as int? ?? 0;
    final reps = json['reps'] as int? ?? 0;
    final raw = json['setReps'];
    final parsed = <int>[
      if (raw is List)
        for (final item in raw)
          if (item is int) item,
    ];
    return Completion(
      id: json['id'] as String? ?? '',
      user: json['user'] as String? ?? melissaProfileId,
      movementId: json['movementId'] as String,
      completedAt: DateTime.parse(json['completedAt'] as String),
      sets: sets,
      reps: reps,
      setReps: parsed.isEmpty ? null : parsed,
      side: SlotSide.parse(json['side']),
      weight: weightFromJson(json['weight']),
    );
  }
}

const _keepWeight = Object();

/// A session removed from the calendar, kept until [deletedRetention] ends.
/// Open Trash from the menu to restore it.
class DeletedCompletion {
  const DeletedCompletion({required this.completion, required this.deletedAt});

  final Completion completion;
  final DateTime deletedAt;

  Map<String, dynamic> toJson() => {
    ...completion.toJson(),
    'deletedAt': deletedAt.toUtc().toIso8601String(),
  };

  factory DeletedCompletion.fromJson(Map<String, dynamic> json) {
    return DeletedCompletion(
      completion: Completion.fromJson(json),
      deletedAt: DateTime.parse(json['deletedAt'] as String),
    );
  }
}

/// Rows whose [DeletedCompletion.deletedAt] is still inside the window.
List<DeletedCompletion> keptDeleted(
  List<DeletedCompletion> rows,
  DateTime now,
) {
  return [
    for (final row in rows)
      if (now.difference(row.deletedAt) <= deletedRetention) row,
  ];
}

/// "2 sets · 10 reps", or "2 sets · 10, 8 reps" when the sets differ.
/// A timed movement reads "2 sets · 30 s", or "2 sets · 25 s, 30 s".
String setsRepsLabel(List<int> setReps, {bool seconds = false}) {
  final setLabel = setReps.length == 1 ? '1 set' : '${setReps.length} sets';
  if (setReps.isEmpty) return setLabel;
  final same = setReps.every((count) => count == setReps.first);
  final String repLabel;
  if (seconds) {
    repLabel = same
        ? restLabel(setReps.first)
        : setReps.map(restLabel).join(', ');
  } else {
    repLabel = same
        ? (setReps.first == 1 ? '1 rep' : '${setReps.first} reps')
        : '${setReps.join(', ')} reps';
  }
  return '$setLabel · $repLabel';
}
