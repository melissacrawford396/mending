import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/custom_catalog.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/body_area.dart';
import 'package:mending/domain/exercise_bundle.dart';
import 'package:mending/domain/movement_id.dart';
import 'package:mending/domain/movement_type.dart';
import 'package:mending/domain/movement_visual.dart';
import 'package:mending/main.dart';
import 'package:mending/state/app_model.dart';
import 'package:mending/ui/add_exercise_page.dart';
import 'package:mending/ui/movement_visual_view.dart';
import 'package:mending/ui/share_export.dart';

import 'test_catalog.dart';

/// 1×1 png.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

MovementType _hinge({String id = 'hip-hinge', String name = 'Hip hinge'}) {
  return MovementType(
    id: id,
    name: name,
    area: BodyArea.hips,
    defaultSets: 2,
    defaultReps: 8,
    defaultCooldown: 1,
    defaultPerDay: 1,
    defaultRestSeconds: 30,
    description: 'Hinge at the hips.',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a name becomes a unique slug', () {
    expect(movementSlug('Hip hinge'), 'hip-hinge');
    expect(movementSlug('  Toe   Yoga! '), 'toe-yoga');
    expect(movementSlug('...'), isEmpty);
    expect(nextMovementId('Hip hinge', ['arch-roll']), 'hip-hinge');
    expect(
      nextMovementId('Hip hinge', ['hip-hinge', 'hip-hinge-2']),
      'hip-hinge-3',
    );
  });

  test('a bundled id keeps the bundled record', () {
    final merged = testCatalog.mergeAdded(
      [
        MovementType(
          id: 'arch-roll',
          name: 'Local arch',
          area: BodyArea.feet,
          defaultSets: 1,
          defaultReps: 10,
          defaultCooldown: 1,
          description: 'Not the bundled one.',
        ),
        _hinge(),
      ],
      const [
        MovementVisual(movementId: 'arch-roll', localThumbnail: '/tmp/a.jpg'),
        MovementVisual(movementId: 'hip-hinge', localThumbnail: '/tmp/b.jpg'),
      ],
    );
    expect(merged.byId('arch-roll').name, 'Arch roll');
    expect(
      merged.movements.where((movement) => movement.id == 'arch-roll'),
      hasLength(1),
    );
    expect(merged.visualFor('arch-roll').localThumbnail, isNull);
    expect(merged.byId('hip-hinge').name, 'Hip hinge');
    expect(merged.visualFor('hip-hinge').localThumbnail, '/tmp/b.jpg');
  });

  test('a saved exercise reloads from disk and exports its photo', () async {
    final root = await Directory.systemTemp.createTemp('mending-custom');
    addTearDown(() => root.delete(recursive: true));
    final photo = File('${root.path}/shot.png');
    await photo.writeAsBytes(_png);
    final directory = Directory('${root.path}/store');
    final store = FileCustomCatalogStore(directory);
    await store.save(
      _hinge(),
      mediaPath: photo.path,
      mediaKind: mediaKindImage,
    );

    final loaded = await FileCustomCatalogStore(directory).load();
    expect(loaded.movements.single.name, 'Hip hinge');
    expect(loaded.visuals.single.localThumbnail, endsWith('hip-hinge.png'));
    expect(
      await File(loaded.visuals.single.localThumbnail!).readAsBytes(),
      _png,
    );

    final media = await store.exportMedia();
    expect(media.single.fileName, 'hip-hinge.png');
    expect(media.single.kind, mediaKindImage);
    expect(media.single.bytes, _png);

    final zip = exerciseBundleZip(movements: loaded.movements, media: media);
    final archive = ZipDecoder().decodeBytes(zip);
    final manifest =
        jsonDecode(utf8.decode(archive.findFile('manifest.json')!.content))
            as Map<String, dynamic>;
    expect(manifest['movements'], hasLength(1));
    expect(manifest['visuals'], [
      {
        'movementId': 'hip-hinge',
        'file': 'media/hip-hinge.png',
        'kind': 'image',
      },
    ]);
    expect(archive.findFile('media/hip-hinge.png')!.content, _png);
  });

  test('adding an exercise stars it and leaves a bundled id alone', () async {
    final custom = MemoryCustomCatalogStore();
    await custom.save(
      MovementType(
        id: 'arch-roll',
        name: 'Local arch',
        area: BodyArea.feet,
        defaultSets: 1,
        defaultReps: 10,
        defaultCooldown: 1,
        description: 'Not the bundled one.',
      ),
    );
    final model = AppModel(
      store: MemoryMendingStore(),
      catalog: testCatalog,
      customCatalog: custom,
    );
    await model.load();
    expect(model.catalog.byId('arch-roll').name, 'Arch roll');

    final photo = File(
      '${(await Directory.systemTemp.createTemp('mending-photo')).path}/shot.png',
    );
    await photo.writeAsBytes(_png);
    await model.addExercise(
      _hinge(),
      mediaPath: photo.path,
      mediaKind: mediaKindImage,
    );
    expect(model.catalog.byId('hip-hinge').area, BodyArea.hips);
    expect(model.findExercise('hip-hinge')!.starred, isTrue);
    expect(model.catalog.visualFor('hip-hinge').localThumbnail, photo.path);

    final archive = ZipDecoder().decodeBytes(await model.addedExercisesZip());
    final manifest =
        jsonDecode(utf8.decode(archive.findFile('manifest.json')!.content))
            as Map<String, dynamic>;
    final ids = [
      for (final row in manifest['movements'] as List) (row as Map)['id'],
    ];
    expect(ids, containsAll(['arch-roll', 'hip-hinge']));
    expect(archive.findFile('media/hip-hinge.png')!.content, _png);
  });

  Future<AppModel> start(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final model = AppModel(store: MemoryMendingStore(), catalog: testCatalog);
    await model.load();
    await tester.pumpWidget(MendingApp(model: model));
    await tester.pump();
    return model;
  }

  testWidgets('the add button shows when nothing is starred', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final model = AppModel(
      store: MemoryMendingStore(
        const StoreData(
          initialized: true,
          exercises: [],
          completions: [],
          reviews: [],
          skippedReviewSession: null,
        ),
      ),
      catalog: testCatalog,
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model));
    await tester.pump();
    expect(
      find.text('Nothing starred yet. Choose a body area and star a movement.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('add-exercise')), findsOneWidget);
  });

  testWidgets('the working list can add an exercise', (tester) async {
    final model = await start(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('add-exercise')),
      300,
      scrollable: find.descendant(
        of: find.byKey(const Key('working-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(const Key('add-exercise')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('save-exercise')));
    await tester.pump();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(find.text('Enter a description'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('add-exercise-name')),
      'Hip hinge',
    );
    await tester.enterText(
      find.byKey(const Key('add-exercise-description')),
      'Hinge at the hips.',
    );
    await tester.tap(find.byKey(const Key('new-sets-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('save-exercise')));
    await tester.pumpAndSettle();

    final added = model.catalog.byId('hip-hinge');
    expect(added.defaultSets, 2);
    expect(added.area, BodyArea.feet);
    expect(added.description, 'Hinge at the hips.');
    expect(model.findExercise('hip-hinge')!.starred, isTrue);
    expect(find.text('Hip hinge'), findsOneWidget);
  });

  testWidgets('a chosen photo is the movement visual', (tester) async {
    const photoPath = '/tmp/mending-hip-hinge.png';
    final previousPick = pickExerciseMedia;
    final previousStill = buildLocalStill;
    pickExerciseMedia = (kind) async =>
        PickedMedia(path: photoPath, kind: kind);
    buildLocalStill = (path, fallback) =>
        Text(path, key: const Key('local-still'));
    addTearDown(() {
      pickExerciseMedia = previousPick;
      buildLocalStill = previousStill;
    });

    final model = await start(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('add-exercise')),
      300,
      scrollable: find.descendant(
        of: find.byKey(const Key('working-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(const Key('add-exercise')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
      find.byKey(const Key('add-exercise-name')),
      'Hip hinge',
    );
    await tester.enterText(
      find.byKey(const Key('add-exercise-description')),
      'Hinge at the hips.',
    );
    await tester.ensureVisible(find.byKey(const Key('add-exercise-photo')));
    await tester.tap(find.byKey(const Key('add-exercise-photo')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('save-exercise')));
    await tester.tap(find.byKey(const Key('save-exercise')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save-exercise')), findsNothing);

    await tester.tap(find.text('Hip hinge'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.descendant(
        of: find.byType(MovementVisualView),
        matching: find.byKey(const Key('local-still')),
      ),
      findsOneWidget,
    );
    expect(find.text(photoPath), findsWidgets);
    expect(model.catalog.visualFor('hip-hinge').localThumbnail, photoPath);
  });

  testWidgets('export added exercises shares the zip', (tester) async {
    Uint8List? shared;
    final previous = shareExerciseBundle;
    shareExerciseBundle = (bytes) {
      shared = bytes;
      return Future<void>.value();
    };
    addTearDown(() => shareExerciseBundle = previous);

    final model = await start(tester);
    await model.addExercise(_hinge());
    await tester.pump();

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-advanced')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-export-exercises')));
    await tester.pumpAndSettle();

    final archive = ZipDecoder().decodeBytes(shared!);
    final manifest =
        jsonDecode(utf8.decode(archive.findFile('manifest.json')!.content))
            as Map<String, dynamic>;
    expect((manifest['movements'] as List).single['id'], 'hip-hinge');
    expect(manifest['visuals'], isEmpty);
  });
}
