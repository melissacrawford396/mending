import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/domain/body_area.dart';
import 'package:mending/domain/effective.dart';
import 'package:mending/domain/movement_type.dart';
import 'package:mending/domain/my_exercise.dart';
import 'package:mending/domain/readiness.dart';
import 'package:mending/ui/body_area_icon.dart';
import 'package:mending/ui/movement_visual_view.dart';

import 'test_catalog.dart';

void main() {
  final arch = testCatalog.byId('arch-roll');

  // Monday, November 23, 2026.
  DateTime mon(int hour, [int minute = 0]) =>
      DateTime(2026, 11, 23, hour, minute);
  DateTime tue(int hour) => DateTime(2026, 11, 24, hour);
  DateTime wed(int hour) => DateTime(2026, 11, 25, hour);

  test('empty override follows the current default', () {
    final exercise = MyExercise.from(arch);
    expect(effectiveSets(arch, exercise), 1);
    expect(effectiveReps(arch, exercise), 10);
    expect(effectiveCooldown(arch, exercise), const Cooldown(days: 2));
    expect(effectiveRest(arch, exercise), 30);

    final changed = MovementType(
      id: arch.id,
      name: arch.name,
      area: arch.area,
      defaultSets: 4,
      defaultReps: 8,
      defaultCooldown: 3,
      defaultRestSeconds: 45,
      description: arch.description,
    );
    expect(effectiveSets(changed, exercise), 4);
    expect(effectiveReps(changed, exercise), 8);
    expect(effectiveCooldown(changed, exercise).days, 3);
    expect(effectiveRest(changed, exercise), 45);
  });

  test('an override stays when the default changes', () {
    final exercise = MyExercise(
      user: currentUser,
      movementId: arch.id,
      setsOverride: 3,
      repsOverride: 6,
      cooldownOverride: 5,
      restOverride: 10,
      starred: true,
    );
    final changed = MovementType(
      id: arch.id,
      name: arch.name,
      area: arch.area,
      defaultSets: 4,
      defaultReps: 8,
      defaultCooldown: 3,
      description: arch.description,
    );
    expect(effectiveSets(changed, exercise), 3);
    expect(effectiveReps(changed, exercise), 6);
    expect(effectiveCooldown(changed, exercise).days, 5);
    expect(effectiveRest(changed, exercise), 10);
  });

  test('values past the caps are clamped', () {
    final exercise = MyExercise(
      user: currentUser,
      movementId: arch.id,
      setsOverride: 99,
      repsOverride: 99,
      cooldownOverride: 30,
      starred: true,
    );
    expect(effectiveSets(arch, exercise), maxSets);
    expect(effectiveReps(arch, exercise), 99);
    expect(
      effectiveReps(arch, exercise.copyWith(repsOverride: 999)),
      maxHoldSeconds,
    );
    expect(
      effectiveReps(arch, exercise.copyWith(timedOverride: false)),
      maxReps,
    );
    expect(effectiveCooldown(arch, exercise).days, maxCooldownDays);
    expect(
      effectiveCooldown(
        arch,
        exercise.copyWith(perDayOverride: 2, gapHoursOverride: 5),
      ),
      const Cooldown(perDay: 2, gapHours: 5),
    );
  });

  test('the gap follows the frequency', () {
    expect(const Cooldown(perDay: 3).gapHours, 4);
    expect(const Cooldown(perDay: 2).gapHours, 8);
    expect(const Cooldown().gapHours, 18);
    expect(const Cooldown(days: 2).gapHours, 42);
    expect(const Cooldown(days: 7).gapHours, 162);
    expect(Cooldown.atStep(0).label, '3x a day, 4 h apart');
    expect(Cooldown.atStep(1).label, '2x a day, 8 h apart');
    expect(Cooldown.atStep(2).label, 'every day');
    expect(Cooldown.atStep(3).label, 'every 2 days');

    final thrice = MyExercise(
      user: currentUser,
      movementId: arch.id,
      perDayOverride: 3,
      starred: true,
    );
    expect(effectiveCooldown(arch, thrice).gapHours, 4);
    expect(
      effectiveCooldown(arch, thrice.copyWith(gapHoursOverride: 6)).gapHours,
      6,
    );
  });

  test('3x a day, 4 h apart, locks after the third', () {
    const thrice = Cooldown(perDay: 3);
    expect(readyAt([mon(7)], thrice), mon(11));
    expect(readyAt([mon(7), mon(11)], thrice), mon(15));
    expect(readyAt([mon(7), mon(11), mon(15)], thrice), tue(4));
  });

  test('the Cooldown scale runs from 3x a day to every 7 days', () {
    final labels = [
      for (var step = 0; step <= Cooldown.lastStep; step++)
        Cooldown.atStep(step).frequency,
    ];
    expect(labels, [
      '3x a day',
      '2x a day',
      'every day',
      'every 2 days',
      'every 3 days',
      'every 4 days',
      'every 5 days',
      'every 6 days',
      'every 7 days',
    ]);
    for (var step = 0; step <= Cooldown.lastStep; step++) {
      expect(Cooldown.atStep(step).step, step);
    }
  });

  test('a day starts at 4 AM', () {
    expect(dayStartOf(mon(21)), mon(4));
    expect(dayStartOf(tue(1)), mon(4));
    expect(dayStartOf(tue(4)), tue(4));
  });

  test('no log row means ready', () {
    final status = exerciseStatus(
      now: wed(8),
      completedTimes: const [],
      cooldown: const Cooldown(days: 2),
    );
    expect(status.ready, isTrue);
    expect(status.label, 'Ready');
  });

  test('every day waits 18 hours from the last completion', () {
    const daily = Cooldown();
    expect(readyAt([mon(21)], daily), tue(15));
    expect(readyAt([tue(1)], daily), tue(19));
    expect(
      exerciseStatus(
        now: mon(22),
        completedTimes: [mon(21)],
        cooldown: daily,
      ).label,
      'Ready in 17h 0m',
    );
    expect(isReady(tue(15), [mon(21)], daily), isTrue);
    expect(isReady(tue(4), [mon(21)], daily), isFalse);
    expect(
      cooldownProgress(
        now: mon(21),
        completedTimes: [mon(21)],
        cooldown: daily,
      ),
      0,
    );
    expect(
      cooldownProgress(now: tue(6), completedTimes: [mon(21)], cooldown: daily),
      closeTo(0.5, 0.001),
    );
    expect(
      cooldownProgress(
        now: tue(15),
        completedTimes: [mon(21)],
        cooldown: daily,
      ),
      1,
    );
    expect(
      cooldownProgress(now: wed(8), completedTimes: const [], cooldown: daily),
      1,
    );
  });

  test('every 2 days waits 42 hours from the last completion', () {
    const everyOther = Cooldown(days: 2);
    expect(readyAt([mon(8)], everyOther), wed(2));
    expect(isReady(tue(12), [mon(8)], everyOther), isFalse);
    expect(isReady(wed(2), [mon(8)], everyOther), isTrue);
  });

  test('2 a day waits for the gap, then locks until 4 AM', () {
    const twice = Cooldown(perDay: 2, gapHours: 8);
    expect(readyAt([mon(7)], twice), mon(15));
    expect(isReady(mon(14), [mon(7)], twice), isFalse);
    expect(isReady(mon(15), [mon(7)], twice), isTrue);
    expect(readyAt([mon(7), mon(15)], twice), tue(4));
    expect(readyAt([mon(23)], twice), tue(4));
  });

  test('every body area has an outline icon', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final area in BodyArea.values) {
      final bytes = await rootBundle.load(bodyIconAsset(area));
      expect(bytes.lengthInBytes, greaterThan(0), reason: area.name);
    }
  });

  test('every listed clip and thumbnail is bundled', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final ids = testCatalog.movements.map((movement) => movement.id);
    for (final visual in testCatalog.visuals) {
      expect(ids, contains(visual.movementId));
      for (final path in [visual.representation, visual.thumbnail]) {
        expect(path, isNotNull, reason: visual.movementId);
        final bytes = await rootBundle.load(assetFor(path!));
        expect(bytes.lengthInBytes, greaterThan(0), reason: path);
      }
    }
  });
}
