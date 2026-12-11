import 'package:flutter_test/flutter_test.dart';
import 'package:mending/domain/exercise_export.dart';
import 'package:mending/domain/my_exercise.dart';

import 'test_catalog.dart';

void main() {
  test('the export lists each exercise at the sets and reps in use', () {
    final text = exerciseSettingsExport(testCatalog, [
      MyExercise(
        user: currentUser,
        movementId: 'arch-roll',
        setsOverride: 3,
        repsOverride: 12,
        starred: true,
      ),
    ]);
    expect(text, contains('Arch roll (arch-roll): 3 sets, 12 s'));
    expect(text, contains('Ankle stretch (ankle-stretch): 2 sets, 30 s'));
    expect(text, contains('High plank (high-plank): 2 sets, 20 s'));
    expect(text, contains('Fire hydrant (fire-hydrant): 1 set, 10 s'));
    expect(text, contains('Knee circle (knee-circle): 1 set, 10 s'));
    expect(text, contains('Reverse circle (reverse-circle): 1 set, 10 s'));
    expect(text, contains('Kick back (kick-back): 1 set, 10 s'));
    expect(text.indexOf('Arch roll'), lessThan(text.indexOf('High plank')));
  });
}
