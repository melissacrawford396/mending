/// Army rank earned by finishing a routine [times] times.
///
/// None until the first finish. Each finish counts once, however many
/// exercises are in the routine.
String? routineRank(int times) {
  if (times >= 365) return 'General';
  if (times >= 200) return 'Colonel';
  if (times >= 100) return 'Major';
  if (times >= 50) return 'Captain';
  if (times >= 25) return 'Lieutenant';
  if (times >= 10) return 'Sergeant';
  if (times >= 5) return 'Corporal';
  if (times >= 1) return 'Private';
  return null;
}

/// Spoken form of [routineRank], such as "Sergeant, 12 times".
String routineRankLabel(int times) {
  final rank = routineRank(times);
  if (rank == null) return '';
  final noun = times == 1 ? 'time' : 'times';
  return '$rank, $times $noun';
}
