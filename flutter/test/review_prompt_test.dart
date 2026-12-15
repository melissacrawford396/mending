import 'package:flutter_test/flutter_test.dart';
import 'package:mending/domain/body_area.dart';
import 'package:mending/domain/completion.dart';
import 'package:mending/domain/profile.dart';
import 'package:mending/domain/review_prompt.dart';
import 'package:mending/domain/review_row.dart';
import 'package:mending/domain/sensation.dart';

void main() {
  final now = DateTime(2026, 11, 25, 8);
  Completion row(String id, DateTime at) {
    return Completion(
      user: melissaProfileId,
      movementId: id,
      completedAt: at,
      sets: 1,
      reps: 10,
    );
  }

  BodyArea areaOf(String id) {
    return switch (id) {
      'ankle-stretch' => BodyArea.ankles,
      _ => BodyArea.feet,
    };
  }

  PendingReview? ask(
    List<Completion> completions, {
    List<ReviewRow>? reviews,
    String? skipped,
  }) {
    return pendingReview(
      now: now,
      user: melissaProfileId,
      completions: completions,
      reviews: reviews ?? const [],
      skippedSessionKey: skipped,
      areaOf: areaOf,
    );
  }

  test('nothing to ask when there is no log or the session is today', () {
    expect(ask(const []), isNull);
    expect(ask([row('toe-flex', DateTime(2026, 11, 25, 7))]), isNull);
  });

  test('asks about the previous day and skips an older day', () {
    final pending = ask([
      row('arch-roll', DateTime(2026, 11, 23, 9)),
      row('toe-flex', DateTime(2026, 11, 24, 9)),
      row('ankle-stretch', DateTime(2026, 11, 24, 9, 30)),
    ]);
    expect(pending!.sessionKey, '2026-11-24');
    expect(pending.items.map((item) => item.movementId), [
      'ankle-stretch',
      'toe-flex',
    ]);
  });

  test('a skipped session and a saved answer are not asked again', () {
    final toe = row('toe-flex', DateTime(2026, 11, 24, 9));
    final arch = row('arch-roll', DateTime(2026, 11, 24, 9));
    expect(ask([toe], skipped: '2026-11-24'), isNull);
    final pending = ask(
      [toe, arch],
      reviews: [
        ReviewRow(
          user: melissaProfileId,
          movementId: 'toe-flex',
          area: BodyArea.feet,
          reviewedAt: now,
          exercisedAt: toe.completedAt,
          sensation: Sensation.fine,
        ),
      ],
    );
    expect(pending, isNull);
    final stillOpen = ask(
      [toe, arch, row('ankle-stretch', DateTime(2026, 11, 24, 10))],
      reviews: [
        ReviewRow(
          user: melissaProfileId,
          movementId: '',
          area: BodyArea.feet,
          reviewedAt: now,
          exercisedAt: trackedMoment(DateTime(2026, 11, 24)),
          sensation: Sensation.fine,
        ),
      ],
    );
    expect(stillOpen!.items.single.movementId, 'ankle-stretch');
  });

  test('older sensation names still load', () {
    expect(Sensation.parse('muscleSoreness'), Sensation.sore);
    expect(Sensation.parse('stingingPain'), Sensation.sharp);
    expect(Sensation.parse('hurt'), Sensation.hurt);
    expect(Sensation.parse('fine'), Sensation.fine);
  });
}
