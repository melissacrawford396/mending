import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/custom_catalog.dart';
import 'package:mending/domain/media_kind.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/body_area.dart';
import 'package:mending/domain/exercise_bundle.dart';
import 'package:mending/domain/movement_id.dart';
import 'package:mending/domain/movement_type.dart';
import 'package:mending/domain/movement_visual.dart';
import 'package:mending/domain/my_exercise.dart';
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
    defaultFrequency: 1,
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
          defaultFrequency: 1,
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
    await store.save(_hinge(), thumbnailPath: photo.path);

    final loaded = await FileCustomCatalogStore(directory).load();
    expect(loaded.movements.single.name, 'Hip hinge');
    expect(loaded.visuals.single.localThumbnail, endsWith('hip-hinge.png'));
    expect(
      await File(loaded.visuals.single.localThumbnail!).readAsBytes(),
      _png,
    );

    final media = await store.exportMedia();
    expect(media.single.fileName, 'hip-hinge.png');
    expect(media.single.kind, MediaKind.image.name);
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

  test('an old one-file catalog row still loads', () async {
    final root = await Directory.systemTemp.createTemp('mending-old-visual');
    addTearDown(() => root.delete(recursive: true));
    final directory = Directory('${root.path}/store');
    await Directory('${directory.path}/media').create(recursive: true);
    await File('${directory.path}/media/hip-hinge.png').writeAsBytes(_png);
    await File('${directory.path}/catalog.json').writeAsString(
      jsonEncode({
        'schemaVersion': 1,
        'movements': [_hinge().toJson()],
        'visuals': [
          {'movementId': 'hip-hinge', 'file': 'hip-hinge.png', 'kind': 'image'},
        ],
      }),
    );

    final loaded = await FileCustomCatalogStore(directory).load();
    expect(loaded.visuals.single.localThumbnail, endsWith('hip-hinge.png'));
    expect(loaded.visuals.single.localRepresentation, isNull);
  });

  test('a thumbnail and a video both reload and export', () async {
    final root = await Directory.systemTemp.createTemp('mending-both');
    addTearDown(() => root.delete(recursive: true));
    final photo = File('${root.path}/shot.png');
    final clip = File('${root.path}/clip.mp4');
    await photo.writeAsBytes(_png);
    await clip.writeAsBytes(const [0, 1, 2, 3]);
    final store = FileCustomCatalogStore(Directory('${root.path}/store'));
    await store.save(_hinge(), thumbnailPath: photo.path, videoPath: clip.path);

    final loaded = await store.load();
    expect(loaded.visuals.single.localThumbnail, endsWith('hip-hinge.png'));
    expect(
      loaded.visuals.single.localRepresentation,
      endsWith('hip-hinge.mp4'),
    );
    expect(
      await File(loaded.visuals.single.localThumbnail!).readAsBytes(),
      _png,
    );
    expect(
      await File(loaded.visuals.single.localRepresentation!).readAsBytes(),
      [0, 1, 2, 3],
    );

    final media = await store.exportMedia();
    expect(media, hasLength(2));
    expect(media.map((item) => item.kind), ['image', 'video']);
  });

  test(
    'trash keeps an exercise and its photo until restore or 7 days',
    () async {
      final root = await Directory.systemTemp.createTemp('mending-trash');
      addTearDown(() => root.delete(recursive: true));
      final photo = File('${root.path}/shot.png');
      await photo.writeAsBytes(_png);
      final store = FileCustomCatalogStore(Directory('${root.path}/store'));
      await store.save(_hinge(), thumbnailPath: photo.path);
      final thumb = (await store.load()).visuals.single.localThumbnail!;
      final row = MyExercise.from(_hinge(), starred: true);
      await store.moveToTrash(_hinge(), row, DateTime(2026, 11, 1));

      expect((await store.load()).movements, isEmpty);
      expect((await store.exportMedia()), isEmpty);
      expect((await store.loadTrash()).single.exercise.starred, isTrue);
      expect(await store.reservedIds(), {'hip-hinge'});
      expect(await File(thumb).readAsBytes(), _png);

      final restored = await store.restore('hip-hinge');
      expect(restored!.starred, isTrue);
      final back = await store.load();
      expect(back.movements.single.name, 'Hip hinge');
      expect(
        await File(back.visuals.single.localThumbnail!).readAsBytes(),
        _png,
      );

      await store.moveToTrash(_hinge(), restored, DateTime.utc(2026, 11, 1));
      await store.purgeTrash(DateTime.utc(2026, 11, 8));
      expect(await store.loadTrash(), hasLength(1));
      await store.purgeTrash(DateTime.utc(2026, 11, 9));
      expect(await store.loadTrash(), isEmpty);
      expect(await File(thumb).exists(), isFalse);
    },
  );

  test(
    'delete moves an added exercise to trash and refuses a bundled id',
    () async {
      final model = AppModel(
        store: MemoryMendingStore(),
        catalog: testCatalog,
        customCatalog: MemoryCustomCatalogStore(),
        now: () => DateTime(2026, 11, 20),
      );
      await model.load();
      await model.addExercise(_hinge());
      await model.deleteExercise('toe-flex');
      expect(model.catalog.find('toe-flex'), isNotNull);
      expect(model.deletedExercises, isEmpty);

      await model.deleteExercise('hip-hinge');
      expect(model.catalog.find('hip-hinge'), isNull);
      expect(model.findExercise('hip-hinge'), isNull);
      expect(model.deletedExercises.single.exercise.starred, isTrue);
      expect(model.takenMovementIds(), contains('hip-hinge'));

      await model.restoreExercise('hip-hinge');
      expect(model.catalog.byId('hip-hinge').name, 'Hip hinge');
      expect(model.findExercise('hip-hinge')!.starred, isTrue);
      expect(model.deletedExercises, isEmpty);

      final toe = model.catalog.byId('toe-flex');
      await model.setPassed(toe, true);
      expect(model.findExercise('toe-flex')!.passed, isTrue);
      expect(model.findExercise('toe-flex')!.starred, isFalse);
      await model.setStarred(toe, true);
      expect(model.findExercise('toe-flex')!.starred, isTrue);
      expect(model.findExercise('toe-flex')!.passed, isFalse);
    },
  );

  test('adding an exercise stars it and leaves a bundled id alone', () async {
    final custom = MemoryCustomCatalogStore();
    await custom.save(
      MovementType(
        id: 'arch-roll',
        name: 'Local arch',
        area: BodyArea.feet,
        defaultSets: 1,
        defaultReps: 10,
        defaultFrequency: 1,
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
    await model.addExercise(_hinge(), thumbnailPath: photo.path);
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
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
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
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();
    await openExercises(tester);
    expect(find.byKey(const Key('add-custom-exercise')), findsOneWidget);
    expect(find.text('Add Exercise'), findsOneWidget);
  });

  testWidgets('the Exercises tab can add an exercise', (tester) async {
    final model = await start(tester);
    await openAddExercise(tester);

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
    expect(find.text('Frequency'), findsNothing);
    expect(find.text('Rest'), findsNothing);
    expect(find.text('Sets'), findsNothing);
    expect(find.text('Thumbnail'), findsOneWidget);
    expect(find.text('Video'), findsOneWidget);
    expect(find.text('Type'), findsOneWidget);
    expect(find.text('Duration'), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-exercise-type-reps')));
    await tester.pump();
    expect(find.text('Reps'), findsWidgets);
    expect(
      find.descendant(
        of: find.byKey(const Key('add-exercise-reps-pill')),
        matching: find.text('10 r'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('add-exercise-reps-edit')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('add-exercise-reps-field')),
      '15',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-exercise-reps-edit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-exercise-type-time')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('add-exercise-duration')),
        matching: find.text('30 s'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('save-exercise')));
    await tester.pumpAndSettle();

    final added = model.catalog.byId('hip-hinge');
    expect(added.defaultSets, 1);
    expect(added.timed, isTrue);
    expect(added.defaultReps, 30);
    expect(added.area, BodyArea.feet);
    expect(added.description, 'Hinge at the hips.');
    expect(model.findExercise('hip-hinge')!.starred, isTrue);
    await tester.scrollUntilVisible(
      find.text('Hip hinge'),
      400,
      scrollable: find.descendant(
        of: find.byKey(const Key('exercise-list')),
        matching: find.byType(Scrollable),
      ),
    );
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
    await openAddExercise(tester);
    await tester.enterText(
      find.byKey(const Key('add-exercise-name')),
      'Hip hinge',
    );
    await tester.enterText(
      find.byKey(const Key('add-exercise-description')),
      'Hinge at the hips.',
    );
    await tester.ensureVisible(find.byKey(const Key('add-exercise-thumbnail')));
    await tester.tap(find.byKey(const Key('add-exercise-thumbnail')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('save-exercise')));
    await tester.tap(find.byKey(const Key('save-exercise')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save-exercise')), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Hip hinge'),
      400,
      scrollable: find.descendant(
        of: find.byKey(const Key('exercise-list')),
        matching: find.byType(Scrollable),
      ),
    );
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

  testWidgets('a video with no thumbnail uses its first frame in the list', (
    tester,
  ) async {
    const clipPath = '/tmp/mending-hip-hinge.mp4';
    final previousPick = pickExerciseMedia;
    final previousFrame = buildVideoFirstFrame;
    pickExerciseMedia = (kind) async => PickedMedia(path: clipPath, kind: kind);
    buildVideoFirstFrame = (path, fallback) =>
        Text(path, key: const Key('video-frame'));
    addTearDown(() {
      pickExerciseMedia = previousPick;
      buildVideoFirstFrame = previousFrame;
    });

    final model = await start(tester);
    await openAddExercise(tester);
    await tester.enterText(
      find.byKey(const Key('add-exercise-name')),
      'Hip hinge',
    );
    await tester.enterText(
      find.byKey(const Key('add-exercise-description')),
      'Hinge at the hips.',
    );
    await tester.ensureVisible(find.byKey(const Key('add-exercise-video')));
    await tester.tap(find.byKey(const Key('add-exercise-video')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('video-frame')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('save-exercise')));
    await tester.tap(find.byKey(const Key('save-exercise')));
    await tester.pumpAndSettle();

    expect(model.catalog.visualFor('hip-hinge').localRepresentation, clipPath);
    expect(model.catalog.visualFor('hip-hinge').localThumbnail, isNull);
    await tester.scrollUntilVisible(
      find.text('Hip hinge'),
      400,
      scrollable: find.descendant(
        of: find.byKey(const Key('exercise-list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.byKey(const Key('video-frame')), findsWidgets);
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
    await tester.ensureVisible(find.byKey(const Key('menu-advanced')));
    await tester.tap(find.byKey(const Key('menu-advanced')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-export-exercises')));
    await tester.tap(find.byKey(const Key('menu-export-exercises')));
    await tester.pumpAndSettle();

    final archive = ZipDecoder().decodeBytes(shared!);
    final manifest =
        jsonDecode(utf8.decode(archive.findFile('manifest.json')!.content))
            as Map<String, dynamic>;
    expect((manifest['movements'] as List).single['id'], 'hip-hinge');
    expect(manifest['visuals'], isEmpty);
  });

  testWidgets('deleting an added exercise can be restored from Trash', (
    tester,
  ) async {
    final model = await start(tester);
    await model.addExercise(_hinge());
    await tester.pump();
    await openExercises(tester);
    await tester.scrollUntilVisible(
      find.text('Hip hinge'),
      400,
      scrollable: find.descendant(
        of: find.byKey(const Key('exercise-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('Hip hinge'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exercise-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-exercise')));
    await tester.pumpAndSettle();
    expect(
      find.text('You can restore it from Trash for 7 days.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Hip hinge'), findsNothing);

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-advanced')));
    await tester.tap(find.byKey(const Key('menu-advanced')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-trash')));
    await tester.tap(find.byKey(const Key('menu-trash')));
    await tester.pumpAndSettle();
    expect(find.text('Hip hinge'), findsOneWidget);
    expect(find.text('Exercise'), findsOneWidget);
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing deleted in the last 7 days.'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Hip hinge'),
      400,
      scrollable: find.descendant(
        of: find.byKey(const Key('exercise-list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Hip hinge'), findsOneWidget);
    expect(model.findExercise('hip-hinge')!.starred, isTrue);
  });
}

Future<void> openExercises(WidgetTester tester) async {
  await tester.tap(find.text('Exercises'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> openAddExercise(WidgetTester tester) async {
  await openExercises(tester);
  await tester.tap(find.byKey(const Key('add-custom-exercise')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}
