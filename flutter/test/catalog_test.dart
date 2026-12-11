import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/catalog.dart';
import 'package:mending/data/catalog_source.dart';
import 'package:mending/domain/body_area.dart';
import 'package:mending/domain/effective.dart';
import 'package:mending/domain/equipment.dart';
import 'package:mending/domain/my_exercise.dart';

import 'test_catalog.dart';

const _repPresses = {
  'dumbbell-bench-press',
  'incline-dumbbell-bench-press',
  'seated-dumbbell-shoulder-press',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled asset loads the same catalog as the file', () async {
    final catalog = await AssetCatalogSource().load();
    expect(
      catalog.movements.map((movement) => movement.id),
      testCatalog.movements.map((movement) => movement.id),
    );
    expect(catalog.visuals, hasLength(testCatalog.visuals.length));
  });

  test('ids are unique and every reference points at a movement', () {
    final ids = testCatalog.movements.map((movement) => movement.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    for (final movement in testCatalog.movements) {
      expect(movement.id, matches(RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$')));
      expect(movement.name, isNotEmpty, reason: movement.id);
      expect(movement.description, isNotEmpty, reason: movement.id);
    }
    for (final visual in testCatalog.visuals) {
      expect(ids, contains(visual.movementId));
    }
    for (final id in starterMovementIds) {
      expect(ids, contains(id));
    }
  });

  test('every movement sets the schedule fields within the caps', () {
    final raw =
        jsonDecode(File(movementsAsset).readAsStringSync())
            as Map<String, dynamic>;
    for (final row in raw['movements'] as List) {
      final json = row as Map<String, dynamic>;
      for (final key in const [
        'defaultSets',
        'defaultReps',
        'defaultFrequency',
        'defaultPerDay',
        'defaultRestSeconds',
      ]) {
        expect(json[key], isA<int>(), reason: '${json['id']} $key');
      }
    }
    for (final movement in testCatalog.movements) {
      final reason = movement.id;
      expect(
        movement.defaultSets,
        inInclusiveRange(1, maxSets),
        reason: reason,
      );
      expect(
        movement.defaultReps,
        inInclusiveRange(1, movement.timed ? maxHoldSeconds : maxReps),
        reason: reason,
      );
      expect(
        movement.timed,
        _repPresses.contains(movement.id) ? isFalse : isTrue,
        reason: reason,
      );
      if (movement.id == 'ankle-stretch') {
        expect(movement.defaultReps, 30);
      }
      expect(
        movement.defaultFrequency,
        inInclusiveRange(1, maxFrequencyDays),
        reason: reason,
      );
      expect(
        movement.defaultPerDay,
        inInclusiveRange(1, maxPerDay),
        reason: reason,
      );
      expect(
        movement.defaultRestSeconds,
        inInclusiveRange(0, maxRestSeconds),
        reason: reason,
      );
      if (movement.steps.isNotEmpty) {
        expect(movement.defaultSets, movement.walkSets, reason: reason);
      }
    }
  });

  test('step up is a sided knee hold every other day', () {
    final step = testCatalog.byId('step-up');
    expect(step.name, 'Step up');
    expect(step.area, BodyArea.knees);
    expect(step.sided, isTrue);
    expect(step.bothSides, isFalse);
    expect(step.defaultSets, 3);
    expect(step.defaultReps, 45);
    expect(step.defaultFrequency, 2);
    expect(step.timed, isTrue);
    expect(testCatalog.byId('hip-circuit').sided, isFalse);
  });

  test('the hip circuit walks each move on the left, then the right', () {
    final hip = testCatalog.byId('hip-circuit');
    expect(hip.bothSides, isTrue);
    expect(hip.steps.map((step) => step.name), [
      'Fire hydrant',
      'Knee circle',
      'Reverse circle',
      'Kick back',
    ]);
    expect(hip.defaultSets, 8);
    expect(hip.defaultRestSeconds, 0);
    expect(hip.stepForSet(1)?.name, 'Fire hydrant');
    expect(hip.sideForSet(1), 'Left side');
    expect(hip.stepForSet(4)?.name, 'Kick back');
    expect(hip.sideForSet(4), 'Left side');
    expect(hip.stepForSet(5)?.name, 'Fire hydrant');
    expect(hip.sideForSet(5), 'Right side');
    expect(hip.stepForSet(8)?.name, 'Kick back');
    expect(hip.sideForSet(9), isNull);
    expect(
      effectiveSets(
        hip,
        MyExercise(
          user: currentUser,
          movementId: hip.id,
          setsOverride: 99,
          starred: false,
        ),
      ),
      hip.walkSets,
    );
  });

  test('missing optional fields use defaults and unknown ones are ignored', () {
    final catalog = MovementCatalog.fromJson(
      movements: {
        'schemaVersion': 1,
        'movements': [
          {'id': 'neck-roll', 'area': 'neck', 'unknown': true},
        ],
      },
      visuals: {'schemaVersion': 1},
    );
    final movement = catalog.byId('neck-roll');
    expect(movement.name, 'neck-roll');
    expect(movement.area, BodyArea.neck);
    expect(movement.defaultSets, 1);
    expect(movement.defaultPerDay, 1);
    expect(movement.defaultRestSeconds, 30);
    expect(movement.description, isEmpty);
    expect(movement.steps, isEmpty);
    expect(movement.bothSides, isFalse);
    expect(movement.sided, isFalse);
    expect(movement.equipment, isEmpty);
    expect(movement.stepForSet(1), isNull);
    expect(catalog.visualFor('neck-roll').representation, isNull);
  });

  test('the dumbbell presses count reps', () {
    expect(testCatalog.byId('dumbbell-bench-press').area, BodyArea.chest);
    expect(
      testCatalog.byId('incline-dumbbell-bench-press').area,
      BodyArea.chest,
    );
    expect(
      testCatalog.byId('seated-dumbbell-shoulder-press').area,
      BodyArea.shoulders,
    );
    for (final id in _repPresses) {
      final press = testCatalog.byId(id);
      expect(press.timed, isFalse, reason: id);
      expect(press.sided, isFalse, reason: id);
      expect(press.defaultSets, 3, reason: id);
      expect(press.defaultReps, 10, reason: id);
      expect(press.defaultFrequency, 2, reason: id);
      expect(press.defaultRestSeconds, 60, reason: id);
      expect(press.description, isNotEmpty, reason: id);
      expect(press.equipment, [Equipment.dumbbells], reason: id);
    }
    expect(testCatalog.byId('arch-roll').equipment, isEmpty);
  });

  test('a newer catalog schema is refused', () {
    expect(
      () => MovementCatalog.fromJson(
        movements: {'schemaVersion': catalogSchemaVersion + 1},
        visuals: {'schemaVersion': 1},
      ),
      throwsFormatException,
    );
  });
}
