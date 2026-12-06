import 'body_area.dart';
import 'completion.dart';
import 'review_row.dart';

class PendingReview {
  const PendingReview({required this.sessionKey, required this.items});

  /// Local calendar day of the session, `yyyy-MM-dd`.
  final String sessionKey;
  final List<Completion> items;
}

String sessionKeyFor(DateTime time) {
  final local = time.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}

bool sameLocalDay(DateTime a, DateTime b) {
  final left = a.toLocal();
  final right = b.toLocal();
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

/// Noon on the local calendar day of [day]. A tracked feeling uses this so it
/// stays on that day and is not tied to one exercise.
DateTime trackedMoment(DateTime day) {
  final local = day.toLocal();
  return DateTime(local.year, local.month, local.day, 12);
}

/// The newest feeling for [area] on the local day of [day].
ReviewRow? latestFeeling(
  List<ReviewRow> reviews,
  String user,
  BodyArea area,
  DateTime day,
) {
  ReviewRow? latest;
  for (final review in reviews) {
    if (review.user != user || review.area != area) continue;
    if (!sameLocalDay(review.exercisedAt, day)) continue;
    if (latest == null || review.reviewedAt.isAfter(latest.reviewedAt)) {
      latest = review;
    }
  }
  return latest;
}

/// Exercises from the last day you trained, when that day is before [now].
///
/// [areaOf] maps a movement to the body part that was exercised. One saved
/// feeling for that part covers every exercise of it on that day.
PendingReview? pendingReview({
  required DateTime now,
  required String user,
  required List<Completion> completions,
  required List<ReviewRow> reviews,
  required String? skippedSessionKey,
  required BodyArea Function(String movementId) areaOf,
}) {
  final mine = [
    for (final row in completions)
      if (row.user == user) row,
  ];
  if (mine.isEmpty) return null;
  mine.sort((a, b) => a.completedAt.compareTo(b.completedAt));
  final latest = mine.last;
  if (sameLocalDay(latest.completedAt, now)) return null;
  final key = sessionKeyFor(latest.completedAt);
  if (skippedSessionKey == key) return null;

  final latestById = <String, Completion>{};
  for (final row in mine) {
    if (!sameLocalDay(row.completedAt, latest.completedAt)) continue;
    final existing = latestById[row.movementId];
    if (existing == null || row.completedAt.isAfter(existing.completedAt)) {
      latestById[row.movementId] = row;
    }
  }

  final items = [
    for (final row in latestById.values)
      if (!_isReviewed(row, reviews, user, areaOf(row.movementId))) row,
  ]..sort((a, b) => a.movementId.compareTo(b.movementId));
  if (items.isEmpty) return null;
  return PendingReview(sessionKey: key, items: items);
}

bool _isReviewed(
  Completion row,
  List<ReviewRow> reviews,
  String user,
  BodyArea area,
) {
  for (final review in reviews) {
    if (review.user != user || review.area != area) continue;
    if (sameLocalDay(review.exercisedAt, row.completedAt)) return true;
  }
  return false;
}
