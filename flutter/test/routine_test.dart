import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/body_area.dart';
import 'package:mending/domain/exercise_order.dart';
import 'package:mending/domain/movement_type.dart';
import 'package:mending/domain/my_exercise.dart';
import 'package:mending/domain/rank.dart';
import 'package:mending/domain/routine.dart';
import 'package:mending/domain/effective.dart';
import 'package:mending/domain/session_plan.dart';

void main() {
  MovementType movement(String id, String name, BodyArea area) {
    return MovementType(
      id: id,
      name: name,
      area: area,
      defaultSets: 1,
      defaultReps: 10,
      defaultFrequency: 1,
      defaultPerDay: 1,
      defaultRestSeconds: 30,
      description: name,
    );
  }

  test('a routine ranks up with how often it is finished', () {
    expect(routineRank(0), isNull);
    expect(routineRank(1), 'Private');
    expect(routineRank(4), 'Private');
    expect(routineRank(5), 'Corporal');
    expect(routineRank(9), 'Corporal');
    expect(routineRank(10), 'Sergeant');
    expect(routineRank(24), 'Sergeant');
    expect(routineRank(25), 'Lieutenant');
    expect(routineRank(49), 'Lieutenant');
    expect(routineRank(50), 'Captain');
    expect(routineRank(99), 'Captain');
    expect(routineRank(100), 'Major');
    expect(routineRank(199), 'Major');
    expect(routineRank(200), 'Colonel');
    expect(routineRank(364), 'Colonel');
    expect(routineRank(365), 'General');
    expect(routineRankLabel(1), 'Private, 1 time');
    expect(routineRankLabel(12), 'Sergeant, 12 times');
  });

  test('an old save with no routines gains the hip circuit', () {
    final data = StoreData.fromJson({
      'initialized': true,
      'exercises': [],
      'completions': [],
      'reviews': [],
    });
    final routine = data.routines.single;
    expect(routine.id, hipCircuitRoutineId);
    expect(routine.name, 'Hip circuit');
    expect(routine.slots.map((slot) => slot.movementId), [
      ...hipCircuitMovementIds,
      ...hipCircuitMovementIds,
    ]);
    expect(
      routine.slots.take(4).every((slot) => slot.side == SlotSide.right),
      isTrue,
    );
    expect(
      routine.slots.skip(4).every((slot) => slot.side == SlotSide.left),
      isTrue,
    );
  });

  test('schema 3 drops a both side and schema 4 keeps one', () {
    final old = StoreData.fromJson({
      'schemaVersion': 3,
      'initialized': true,
      'routines': [
        {
          'id': 'mine',
          'name': 'Mine',
          'slots': [
            {'id': 'a', 'movementId': 'step-up', 'side': 'both'},
            {'id': 'b', 'movementId': 'step-up', 'side': 'left'},
          ],
        },
      ],
    });
    expect(old.routines.single.slots[0].side, isNull);
    expect(old.routines.single.slots[1].side, SlotSide.left);

    final kept = StoreData.fromJson({
      'schemaVersion': 4,
      'initialized': true,
      'routines': [
        {
          'id': 'mine',
          'name': 'Mine',
          'slots': [
            {'id': 'a', 'movementId': 'step-up', 'side': 'both'},
            {'id': 'b', 'movementId': 'step-up', 'side': 'right'},
          ],
        },
      ],
    });
    expect(kept.routines.single.slots[0].side, SlotSide.both);
    expect(kept.routines.single.slots[1].side, SlotSide.right);
  });

  test('schema 3 with no routines stays empty', () {
    final data = StoreData.fromJson({
      'schemaVersion': 3,
      'initialized': true,
      'exercises': [],
      'completions': [],
      'reviews': [],
    });
    expect(data.routines, isEmpty);
  });

  test('a hip circuit slot expands into the eight moves', () {
    final data = StoreData.fromJson({
      'schemaVersion': 2,
      'initialized': true,
      'routines': [
        {
          'id': 'mine',
          'name': 'Mine',
          'slots': [
            {'id': 'rest', 'seconds': 30},
            {'id': 'old', 'movementId': 'hip-circuit'},
            {'id': 'keep', 'movementId': 'toe-flex'},
          ],
        },
      ],
    });
    expect(data.routines, hasLength(1));
    final slots = data.routines.single.slots;
    expect(slots.first.isRest, isTrue);
    expect(slots.last.movementId, 'toe-flex');
    expect(slots, hasLength(10));
    expect(slots[1].movementId, 'fire-hydrant');
    expect(slots[1].side, SlotSide.right);
    expect(slots[4].movementId, 'kick-back');
    expect(slots[4].side, SlotSide.right);
    expect(slots[5].movementId, 'fire-hydrant');
    expect(slots[5].side, SlotSide.left);
    expect(slots[8].movementId, 'kick-back');
    expect(slots[8].side, SlotSide.left);
  });

  test('routine json keeps slots and the loop count', () {
    final routine = Routine(
      id: 'routine-1',
      name: 'Sleepy Teapot',
      sets: 3,
      slots: const [
        RoutineSlot.exercise(id: 'slot-1', movementId: 'toe-flex'),
        RoutineSlot.rest(id: 'slot-2', seconds: 45),
      ],
    );
    final again = Routine.fromJson(routine.toJson());
    expect(again.name, 'Sleepy Teapot');
    expect(again.sets, 3);
    expect(again.slots.first.movementId, 'toe-flex');
    expect(again.slots.first.count, isNull);
    expect(again.slots.last.restSeconds, 45);
    final counted = again.slots.first.copyWith(count: 20);
    expect(counted.isRest, isFalse);
    expect(counted.movementId, 'toe-flex');
    expect(counted.count, 20);
    final saved = Routine.fromJson({
      ...routine.toJson(),
      'slots': [counted.toJson(), again.slots.last.toJson()],
    });
    expect(saved.slots.first.count, 20);
    expect(saved.slots.first.isRest, isFalse);
    expect(again.slots.last.isRest, isTrue);
    expect(again.slots.first.side, isNull);
    expect(saved.slots.first.toJson().containsKey('side'), isFalse);
    final cleared = const RoutineSlot.exercise(
      id: 'slot-1',
      movementId: 'toe-flex',
      side: SlotSide.left,
    ).copyWith(side: null);
    expect(cleared.side, isNull);
    expect(cleared.toJson().containsKey('side'), isFalse);
    final timed = saved.slots.first.copyWith(timed: true);
    expect(RoutineSlot.fromJson(timed.toJson()).timed, isTrue);
    final weighed = timed.copyWith(weight: 9.07);
    expect(RoutineSlot.fromJson(weighed.toJson()).weight, 9.07);
    expect(
      weighed.copyWith(weight: null).toJson().containsKey('weight'),
      isFalse,
    );
    expect(copiedSlot(weighed).weight, 9.07);
    expect(
      RoutineSlot.fromJson({...weighed.toJson(), 'weight': -9.07}).weight,
      9.07,
    );
    expect(again.slots.first.setCount, 1);
    expect(again.slots.first.toJson().containsKey('sets'), isFalse);
    expect(again.slots.first.toJson().containsKey('restSeconds'), isFalse);
    final repeated = weighed.copyWith(sets: 3, seconds: 20);
    expect(repeated.toJson()['sets'], 3);
    expect(repeated.toJson()['restSeconds'], 20);
    expect(RoutineSlot.fromJson(repeated.toJson()).setCount, 3);
    expect(RoutineSlot.fromJson(repeated.toJson()).restSeconds, 20);
    expect(copiedSlot(repeated).setCount, 3);
    expect(copiedSlot(repeated).restSeconds, 20);
    expect(
      RoutineSlot.fromJson({
        'id': 'slot-old',
        'movementId': 'toe-flex',
      }).setCount,
      1,
    );
    expect(
      RoutineSlot.fromJson(
        const RoutineSlot.exercise(
          id: 'slot-0',
          movementId: 'toe-flex',
          count: 0,
        ).toJson(),
      ).count,
      0,
    );
    expect(const RoutineSlot.rest(id: 'rest-0', seconds: 0).restSeconds, 0);
    expect(
      RoutineSlot.fromJson(
        const RoutineSlot.rest(id: 'rest-0', seconds: 0).toJson(),
      ).restSeconds,
      0,
    );
  });

  test('a slot keeps its side and plays one page', () {
    final stepUp = MovementType(
      id: 'step-up',
      name: 'Step up',
      area: BodyArea.knees,
      defaultSets: 3,
      defaultReps: 45,
      defaultFrequency: 2,
      defaultRestSeconds: 30,
      timed: true,
      sided: true,
      description: 'Step up',
    );
    final saved = RoutineSlot.fromJson(
      const RoutineSlot.exercise(
        id: 'a',
        movementId: 'step-up',
        side: SlotSide.left,
      ).toJson(),
    );
    expect(saved.side, SlotSide.left);
    expect(saved.toJson()['side'], 'left');

    final toe = movement('toe-flex', 'Toe flex', BodyArea.feet);
    MovementType? find(String id) => switch (id) {
      'step-up' => stepUp,
      'toe-flex' => toe,
      _ => null,
    };
    final steps = routinePlaySteps(
      slots: const [
        RoutineSlot.exercise(
          id: 'a',
          movementId: 'step-up',
          side: SlotSide.both,
        ),
        RoutineSlot.rest(id: 'b', seconds: 30),
        RoutineSlot.exercise(
          id: 'c',
          movementId: 'step-up',
          side: SlotSide.right,
        ),
        RoutineSlot.exercise(id: 'd', movementId: 'toe-flex'),
      ],
      rounds: 1,
      movementFor: find,
      exerciseFor: (_) => null,
    );
    expect(steps.map((step) => step.isRest), [false, true, false, false]);
    expect(steps.map((step) => step.side), [null, null, 'Right side', null]);
    expect(steps.map((step) => step.playedSide), [
      SlotSide.both,
      null,
      SlotSide.right,
      null,
    ]);
    expect(steps[0].count, 45);
    expect(steps[2].count, 45);
    expect(steps[1].restSeconds, 30);
    expect(steps[0].setCount, 1);
    expect(
      routineDurationSeconds(
        slots: steps.isEmpty
            ? const []
            : [
                const RoutineSlot.exercise(
                  id: 'a',
                  movementId: 'step-up',
                  side: SlotSide.both,
                ),
                const RoutineSlot.rest(id: 'b', seconds: 30),
                const RoutineSlot.exercise(id: 'd', movementId: 'toe-flex'),
              ],
        rounds: 2,
        movementFor: find,
        exerciseFor: (_) => null,
      ),
      (45 + 30) * 2,
    );
  });

  test('play keeps a hold longer than the catalog default', () {
    final toe = movement('toe-flex', 'Toe flex', BodyArea.feet);
    final steps = routinePlaySteps(
      slots: const [
        RoutineSlot.exercise(
          id: 'a',
          movementId: 'toe-flex',
          count: 12 * 60,
          timed: true,
        ),
        RoutineSlot.rest(id: 'b', seconds: 0),
      ],
      rounds: 1,
      movementFor: (_) => toe,
      exerciseFor: (_) => null,
    );
    expect(steps[0].count, 12 * 60);
    expect(steps[1].restSeconds, 0);
    expect(
      routineDurationSeconds(
        slots: const [
          RoutineSlot.exercise(
            id: 'a',
            movementId: 'toe-flex',
            count: 12 * 60,
            timed: true,
          ),
        ],
        rounds: 1,
        movementFor: (_) => toe,
        exerciseFor: (_) => null,
      ),
      12 * 60,
    );
    expect(keptRoutineSlotSeconds(-3), 0);
  });

  test('play repeats an exercise and rests until the last step', () {
    final toe = movement('toe-flex', 'Toe flex', BodyArea.feet);
    final knee = movement('knee-circle', 'Knee circle', BodyArea.knees);
    MovementType? find(String id) => switch (id) {
      'toe-flex' => toe,
      'knee-circle' => knee,
      _ => null,
    };
    final steps = routinePlaySteps(
      slots: const [
        RoutineSlot.exercise(
          id: 'a',
          movementId: 'toe-flex',
          sets: 3,
          seconds: 20,
        ),
        RoutineSlot.exercise(
          id: 'b',
          movementId: 'knee-circle',
          sets: 2,
          seconds: 10,
        ),
      ],
      rounds: 1,
      movementFor: find,
      exerciseFor: (_) => null,
    );
    expect(steps.map((step) => step.isRest), [
      false,
      true,
      false,
      true,
      false,
      true,
      false,
      true,
      false,
    ]);
    expect(steps.map((step) => step.slotId), [
      'a',
      'a',
      'a',
      'a',
      'a',
      'a',
      'b',
      'b',
      'b',
    ]);
    expect(
      [
        for (final step in steps)
          if (!step.isRest) step.setNumber,
      ],
      [1, 2, 3, 1, 2],
    );
    expect(steps[1].restSeconds, 20);
    expect(steps[5].restSeconds, 20);
    expect(steps[7].restSeconds, 10);
    expect(
      routineDurationSeconds(
        slots: const [
          RoutineSlot.exercise(
            id: 'a',
            movementId: 'toe-flex',
            count: 10,
            timed: true,
            sets: 3,
            seconds: 20,
          ),
        ],
        rounds: 1,
        movementFor: find,
        exerciseFor: (_) => null,
      ),
      10 + 20 + 10 + 20 + 10,
    );
    expect(
      routinePlaySteps(
        slots: const [
          RoutineSlot.exercise(
            id: 'a',
            movementId: 'toe-flex',
            sets: 2,
            seconds: 15,
          ),
        ],
        rounds: 2,
        movementFor: find,
        exerciseFor: (_) => null,
      ).map((step) => step.isRest),
      [false, true, false, true, false, true, false],
    );
  });

  test(
    'a custom rest replaces the trailing rest of the exercise before it',
    () {
      final toe = movement('toe-flex', 'Toe flex', BodyArea.feet);
      final steps = routinePlaySteps(
        slots: const [
          RoutineSlot.exercise(
            id: 'a',
            movementId: 'toe-flex',
            sets: 2,
            seconds: 30,
          ),
          RoutineSlot.rest(id: 'rest', seconds: 40),
        ],
        rounds: 1,
        movementFor: (_) => toe,
        exerciseFor: (_) => null,
      );
      expect(steps.map((step) => step.isRest), [false, true, false, true]);
      expect(steps[1].restSeconds, 30);
      expect(steps[3].restSeconds, 40);
      expect(steps.map((step) => step.slotId), ['a', 'a', 'a', 'rest']);
      expect(
        routineDurationSeconds(
          slots: const [
            RoutineSlot.exercise(
              id: 'a',
              movementId: 'toe-flex',
              count: 10,
              timed: true,
              sets: 2,
              seconds: 30,
            ),
            RoutineSlot.rest(id: 'rest', seconds: 40),
          ],
          rounds: 1,
          movementFor: (_) => toe,
          exerciseFor: (_) => null,
        ),
        10 + 30 + 10 + 40,
      );
    },
  );

  test('old cooldown keys load as frequency and a missing kind stays main', () {
    final routine = Routine.fromJson({
      'id': 'routine-old',
      'name': 'Old',
      'cooldownDays': 3,
      'cooldownPerDay': 1,
      'slots': [],
    });
    expect(routine.frequencyDays, 3);
    expect(routine.frequencyPerDay, 1);
    expect(routine.kind, RoutineKind.main);
    final saved = routine.toJson();
    expect(saved['frequencyDays'], 3);
    expect(saved.containsKey('cooldownDays'), isFalse);
    expect(
      Routine.fromJson({...saved, 'kind': 'warmup'}).kind,
      RoutineKind.warmup,
    );

    final exercise = MyExercise.fromJson({
      'movementId': 'arch-roll',
      'cooldownOverride': 4,
    });
    expect(exercise.frequencyOverride, 4);
    expect(exercise.toJson()['frequencyOverride'], 4);

    final movement = MovementType.fromJson({
      'id': 'old-move',
      'area': 'feet',
      'defaultCooldown': 2,
    });
    expect(movement.defaultFrequency, 2);
    expect(movement.toJson()['defaultFrequency'], 2);
  });

  test('a copy adds the next free number', () {
    expect(copiedRoutineName('Morning', const ['Morning']), 'Morning 2');
    expect(
      copiedRoutineName('Morning', const ['Morning', 'Morning 2']),
      'Morning 3',
    );
    expect(copiedRoutineName('Morning 2', const ['Morning 2']), 'Morning 2 2');
  });

  test('generated names skip ones already used', () {
    final taken = [
      for (final adjective in routineAdjectives)
        for (final noun in routineNouns) '$adjective $noun',
    ];
    taken.remove('Wobbly Pebble');
    expect(nextRoutineName(taken, random: Random(1)), 'Wobbly Pebble');
  });

  test('a dragged group keeps its order and lands as a block', () {
    const slots = [
      RoutineSlot.exercise(id: 'a', movementId: 'a'),
      RoutineSlot.exercise(id: 'b', movementId: 'b'),
      RoutineSlot.exercise(id: 'c', movementId: 'c'),
      RoutineSlot.rest(id: 'd'),
    ];
    final moved = placeSlots(slots, const ['b', 'd'], 0);
    expect(moved.map((slot) => slot.id), ['b', 'd', 'a', 'c']);

    final end = placeSlots(slots, const ['a'], slots.length);
    expect(end.map((slot) => slot.id), ['b', 'c', 'd', 'a']);
  });

  test('placeRoutine reorders within a kind and can change kind', () {
    Routine row(String id, RoutineKind kind) =>
        Routine(id: id, name: id, kind: kind);
    final routines = [
      row('a', RoutineKind.main),
      row('w', RoutineKind.warmup),
      row('b', RoutineKind.main),
      row('c', RoutineKind.cooldown),
    ];

    final within = placeRoutine(routines, 'a', RoutineKind.main, 2);
    expect(within.map((routine) => routine.id), ['w', 'b', 'a', 'c']);
    expect(within[2].kind, RoutineKind.main);
    expect(within[0].kind, RoutineKind.warmup);
    expect(within.last.kind, RoutineKind.cooldown);

    final across = placeRoutine(routines, 'a', RoutineKind.cooldown, 0);
    expect(across.map((routine) => routine.id), ['w', 'b', 'a', 'c']);
    expect(across[2].kind, RoutineKind.cooldown);
    expect(across.last.kind, RoutineKind.cooldown);
    expect(across[1].kind, RoutineKind.main);

    final pastEnd = placeRoutine(routines, 'w', RoutineKind.cooldown, 5);
    expect(pastEnd.map((routine) => routine.id), ['a', 'b', 'c', 'w']);
    expect(pastEnd.last.kind, RoutineKind.cooldown);
    expect(pastEnd[0].kind, RoutineKind.main);
    expect(pastEnd[1].kind, RoutineKind.main);

    final missing = placeRoutine(routines, 'missing', RoutineKind.warmup, 0);
    expect(identical(missing, routines), isTrue);
  });

  test('order keys apply in selection order', () {
    final movements = [
      movement('b', 'Bravo', BodyArea.feet),
      movement('a', 'Alpha', BodyArea.shoulders),
      movement('c', 'Charlie', BodyArea.feet),
    ];
    final alphabetical = orderedMovements(
      movements: movements,
      order: const [ExerciseOrder.alphabetical],
      catalogIndex: (id) => id.codeUnitAt(0),
      starred: (_) => false,
      latest: (_) => null,
    );
    expect(alphabetical.map((row) => row.id), ['a', 'b', 'c']);

    final grouped = orderedMovements(
      movements: movements,
      order: const [ExerciseOrder.bodyPart, ExerciseOrder.alphabetical],
      catalogIndex: (id) => 0,
      starred: (_) => false,
      latest: (_) => null,
    );
    expect(grouped.map((row) => row.name), ['Alpha', 'Bravo', 'Charlie']);

    final starredFirst = orderedMovements(
      movements: movements,
      order: const [],
      catalogIndex: (id) => id.codeUnitAt(0),
      starred: (id) => id == 'c',
      latest: (_) => null,
    );
    expect(starredFirst.first.id, 'c');

    final recent = orderedMovements(
      movements: movements,
      order: const [ExerciseOrder.recentlyDone],
      catalogIndex: (id) => 0,
      starred: (_) => false,
      latest: (id) => switch (id) {
        'a' => DateTime(2026, 1, 2),
        'b' => DateTime(2026, 1, 3),
        _ => null,
      },
    );
    expect(recent.map((row) => row.id), ['b', 'a', 'c']);
  });
}
