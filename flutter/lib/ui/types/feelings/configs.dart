import '../../../domain/review_prompt.dart';

/// Last time after a session, or every body part on a history day.
class FeelingsConfig {
  const FeelingsConfig.review(this.pending) : day = null;

  const FeelingsConfig.track(this.day) : pending = null;

  final PendingReview? pending;
  final DateTime? day;

  bool get skip => pending != null;
}
