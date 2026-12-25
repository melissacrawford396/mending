/// Stars earned by finishing a routine [times] times.
///
/// None until the first finish. Each finish counts once, however many
/// exercises are in the routine.
int? routineStars(int times) {
  if (times >= 50) return 5;
  if (times >= 25) return 4;
  if (times >= 10) return 3;
  if (times >= 5) return 2;
  if (times >= 1) return 1;
  return null;
}

/// Spoken form of [routineStars], such as "3 stars, 12 times".
String routineStarsLabel(int times) {
  final stars = routineStars(times);
  if (stars == null) return '';
  final starNoun = stars == 1 ? 'star' : 'stars';
  final timeNoun = times == 1 ? 'time' : 'times';
  return '$stars $starNoun, $times $timeNoun';
}
