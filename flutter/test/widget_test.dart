import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/catalog.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/body_area.dart';
import 'package:mending/domain/completion.dart';
import 'package:mending/domain/my_exercise.dart';
import 'package:mending/domain/sensation.dart';
import 'package:mending/main.dart';
import 'package:mending/state/app_model.dart';
import 'package:mending/ui/area_movements.dart';
import 'package:mending/ui/buzz.dart';
import 'package:mending/ui/body_area_icon.dart';
import 'package:mending/ui/body_figure.dart';
import 'package:mending/ui/movement_visual_view.dart';

import 'test_catalog.dart';

void main() {
  Future<AppModel> start(
    WidgetTester tester, {
    StoreData? initial,
    DateTime Function()? now,
    Size size = const Size(390, 844),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final model = AppModel(
      store: MemoryMendingStore(initial),
      catalog: testCatalog,
      now: now,
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return model;
  }

  testWidgets('starred movements start ready', (tester) async {
    await start(tester);
    expect(find.text('Arch roll'), findsOneWidget);
    expect(find.text('Toe flex'), findsOneWidget);
    expect(find.text('Small shoulder circles'), findsOneWidget);
    expect(find.text('Large arm circles'), findsOneWidget);
    expect(find.text('Ankle stretch'), findsOneWidget);
    expect(find.byType(BodyAreaIcon), findsNWidgets(5));
    expect(find.text('Ready'), findsWidgets);
  });

  testWidgets('marking a movement done starts its countdown', (tester) async {
    final model = await start(
      tester,
      now: () => DateTime(2026, 11, 25, 8),
      size: const Size(390, 1400),
    );
    await tester.tap(find.text('Arch roll'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.descendant(
        of: find.byType(MovementVisualView),
        matching: find.image(
          const AssetImage('assets/visuals/thumbnails/arch-roll.jpg'),
        ),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('lacrosse ball'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byTooltip('Feet'),
      ),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('Mark done'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Mark done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(model.completions.single.movementId, 'arch-roll');
    expect(model.completions.single.sets, 1);
    expect(model.completions.single.reps, 10);
    expect(find.text('Arch roll done'), findsOneWidget);
    expect(find.text('Back to list'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Back to list'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 4500));
    expect(find.text('Ready in 1d 18h'), findsWidgets);
    final waiting = tester
        .widgetList<BodyAreaIcon>(find.byType(BodyAreaIcon))
        .where((icon) => icon.reveal < 1);
    expect(waiting, hasLength(1));
  });

  testWidgets('the check mark returns on its own after five seconds', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 1400));
    await tester.tap(find.text('Arch roll'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('Mark done'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Mark done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Arch roll done'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Arch roll done'), findsNothing);
    expect(find.text('Back to list'), findsNothing);
  });

  Future<void> openMovement(WidgetTester tester, String name) async {
    await tester.tap(find.text(name));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
  }

  testWidgets('Start sits under the clip and the description above Mark done', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 2000));
    await openMovement(tester, 'Arch roll');
    final startButton = tester.getTopLeft(
      find.byKey(const Key('start-exercise')),
    );
    final title = tester.getTopLeft(find.byKey(const Key('exercise-title')));
    final description = tester.getTopLeft(find.textContaining('lacrosse ball'));
    expect(
      tester.getBottomLeft(find.byType(MovementVisualView)).dy,
      lessThanOrEqualTo(title.dy),
    );
    expect(title.dy, lessThan(startButton.dy));
    expect(
      startButton.dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('sets-add'))).dy),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('cooldown-add'))).dy,
      lessThan(tester.getTopLeft(find.text('Description')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Description')).dy,
      lessThan(description.dy),
    );
    expect(
      tester.getTopLeft(find.text('Mark done')).dy,
      greaterThan(description.dy),
    );
    expect(find.text('Doing this now restarts the countdown.'), findsNothing);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    Future<void> expectTitleSize(Size size, double fontSize) async {
      tester.view.physicalSize = size;
      await tester.pump();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('exercise-title')))
            .style
            ?.fontSize,
        closeTo(fontSize, 0.01),
      );
    }

    await expectTitleSize(const Size(390, 2000), 390 * 0.058);
    await expectTitleSize(const Size(800, 900), 22);
    await expectTitleSize(const Size(1200, 900), 28.8);
  });

  testWidgets('pulling past the end stops within a tenth of the screen', (
    tester,
  ) async {
    await start(tester);
    await openMovement(tester, 'Arch roll');
    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    expect(find.byType(GlowingOverscrollIndicator), findsNothing);
    final list = find.byType(Scrollable).last;
    final position = tester.state<ScrollableState>(list).position;
    var physics = position.physics as ScrollPhysics?;
    while (physics != null && physics is! LimitedBouncingScrollPhysics) {
      physics = physics.parent;
    }
    expect(physics, isA<LimitedBouncingScrollPhysics>());

    final limit =
        position.viewportDimension *
        LimitedBouncingScrollPhysics.overscrollFraction;
    await tester.drag(list, const Offset(0, -4000));
    expect(position.pixels, closeTo(position.maxScrollExtent + limit, 1));
    await tester.pumpAndSettle();

    await tester.drag(list, const Offset(0, 4000));
    expect(position.pixels, closeTo(position.minScrollExtent - limit, 1));
    await tester.pumpAndSettle();
  });

  testWidgets('the working list springs back after a pull past the end', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 480));
    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    final scrollable = find.descendant(
      of: find.byKey(const Key('working-list')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));
    final gesture = await tester.startGesture(tester.getCenter(scrollable));
    // The first move has to clear the touch slop or the list never takes the drag.
    await gesture.moveBy(const Offset(0, -20));
    await gesture.moveBy(const Offset(0, -1980));
    final limit =
        position.viewportDimension *
        LimitedBouncingScrollPhysics.overscrollFraction;
    final held = position.pixels;
    expect(held, greaterThan(position.maxScrollExtent));
    expect(held, lessThanOrEqualTo(position.maxScrollExtent + limit + 1));
    await gesture.up();
    // The release frame samples the spring at t = 0, still where the finger
    // left it. The next frame is already on the way back.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(position.pixels, lessThan(held - 8));
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(position.maxScrollExtent, 0.5));
  });

  testWidgets('cooldown steps from every 7 days down to 3x a day', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 2000));
    await openMovement(tester, 'Toe flex');
    final add = find.byKey(const Key('cooldown-add'));
    final remove = find.byKey(const Key('cooldown-remove'));
    IconButton button(Finder finder) => tester.widget<IconButton>(finder);

    expect(find.text('every day'), findsOneWidget);
    expect(find.text('18 h apart'), findsOneWidget);

    await tester.tap(remove);
    await tester.pump();
    expect(find.text('2x a day'), findsOneWidget);
    expect(find.text('Gap'), findsOneWidget);
    expect(find.text('8 h apart'), findsOneWidget);
    await tester.tap(find.byKey(const Key('gap-add')));
    await tester.pump();
    expect(find.text('9 h apart'), findsOneWidget);
    expect(model.findExercise('toe-flex')!.gapHoursOverride, 9);

    await tester.tap(remove);
    await tester.pump();
    expect(find.text('3x a day'), findsOneWidget);
    expect(find.text('4 h apart'), findsOneWidget);
    expect(button(remove).onPressed, isNull);
    final exercise = model.findExercise('toe-flex')!;
    expect(exercise.perDayOverride, 3);
    expect(exercise.gapHoursOverride, isNull);
    expect(exercise.cooldownOverride, 1);

    for (var i = 0; i < 8; i++) {
      await tester.tap(add);
      await tester.pump();
    }
    expect(find.text('every 7 days'), findsOneWidget);
    expect(find.text('162 h apart'), findsOneWidget);
    expect(button(add).onPressed, isNull);

    await tester.tap(find.text('Revert to defaults'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('revert-defaults-confirm')));
    await tester.pump();
    expect(find.text('every day'), findsOneWidget);
    expect(model.findExercise('toe-flex')!.cooldownOverride, isNull);
    expect(model.findExercise('toe-flex')!.perDayOverride, isNull);
  });

  testWidgets('a guided session logs once and moves the row to the bottom', (
    tester,
  ) async {
    final now = DateTime(2026, 11, 25, 8);
    final model = await start(
      tester,
      now: () => now,
      size: const Size(390, 1400),
      initial: StoreData(
        initialized: true,
        exercises: seedExercises(testCatalog),
        completions: [
          Completion(
            user: currentUser,
            movementId: 'toe-flex',
            completedAt: DateTime(2026, 11, 25, 7),
            sets: 1,
            reps: 10,
          ),
        ],
        reviews: const [],
        skippedReviewSession: null,
      ),
    );
    await openMovement(tester, 'Ankle stretch');
    await scrollTo(tester, find.text('Start exercise'));
    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Set 1 of 2'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.text('Hold 30 s'), findsOneWidget);
    await tester.tap(find.byKey(const Key('set-done')));
    await tester.pump();
    expect(find.text('Rest'), findsOneWidget);
    expect(find.text('0:30'), findsOneWidget);
    expect(find.text('Next: set 2 of 2'), findsOneWidget);

    await tester.tap(find.text('Skip rest'));
    await tester.pump();
    expect(find.text('Set 2 of 2'), findsOneWidget);
    expect(model.completions, hasLength(1));

    await tester.tap(find.byKey(const Key('set-done')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Ankle stretch done'), findsOneWidget);
    expect(model.completions, hasLength(2));
    expect(model.completions.last.movementId, 'ankle-stretch');
    expect(model.completions.last.sets, 2);
    expect(model.completions.last.setReps, [30, 30]);
    expect(find.text('Back to list'), findsOneWidget);

    await tester.tap(find.text('Back to list'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('Move to waiting'), findsOneWidget);
    expect(find.text('Ankle stretch done'), findsNothing);

    await tester.pump(const Duration(milliseconds: 4000));
    expect(model.justCompletedId, isNull);
    expect(find.text('Move to waiting'), findsNothing);
    final waiting = tester.getTopLeft(find.text('Waiting')).dy;
    final toe = tester.getTopLeft(find.text('Toe flex')).dy;
    final ankle = tester.getTopLeft(find.text('Ankle stretch')).dy;
    expect(toe, greaterThan(waiting));
    expect(ankle, greaterThan(toe));
  });

  testWidgets('a circuit names each set and walks one side first', (
    tester,
  ) async {
    await start(
      tester,
      size: const Size(390, 1600),
      initial: StoreData(
        initialized: true,
        exercises: [
          MyExercise.from(testCatalog.byId('hip-circuit'), starred: true),
        ],
        completions: const [],
        reviews: const [],
        skippedReviewSession: null,
      ),
    );
    await openMovement(tester, 'Hip circuit');
    await scrollTo(tester, find.byKey(const Key('sets-add')));
    expect(
      tester.widget<IconButton>(find.byKey(const Key('sets-add'))).onPressed,
      isNull,
    );

    await scrollTo(tester, find.text('Start exercise'));
    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Fire hydrant'), findsOneWidget);
    expect(find.text('Left side'), findsOneWidget);
    expect(find.textContaining('Keep the knee bent'), findsOneWidget);
    expect(find.text('Set 1 of 8'), findsNothing);
    expect(find.text('Hold 10 s'), findsOneWidget);

    await tester.tap(find.byKey(const Key('set-done')));
    await tester.pump();
    expect(find.text('Rest'), findsNothing);
    expect(find.text('Knee circle'), findsOneWidget);
    expect(find.text('Left side'), findsOneWidget);
  });

  testWidgets('turning time off counts reps', (tester) async {
    await start(tester, size: const Size(390, 1600));
    await openMovement(tester, 'Toe flex');
    await scrollTo(tester, find.byKey(const Key('exercise-timed')));
    await tester.tap(find.byKey(const Key('exercise-timed')));
    await tester.pump();
    expect(find.text('Reps'), findsOneWidget);

    await scrollTo(tester, find.text('Start exercise'));
    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Do 10 reps'), findsOneWidget);
    expect(find.byKey(const Key('set-ready')), findsNothing);
  });

  testWidgets('a finished hold marks the screen and shifts Done', (
    tester,
  ) async {
    var buzzes = 0;
    final previous = buzzPhone;
    buzzPhone = () {
      buzzes += 1;
      return Future<void>.value();
    };
    addTearDown(() => buzzPhone = previous);

    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await openMovement(tester, 'Ankle stretch');
    await scrollTo(tester, find.text('Start exercise'));
    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('set-ready')), findsNothing);

    clock = clock.add(const Duration(seconds: 30));
    await tester.pump();
    expect(find.byKey(const Key('set-ready')), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
    expect(scaffold.backgroundColor, const Color(0xFFA8E6C3));

    Color? doneColor() {
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('set-done')),
      );
      return button.style?.backgroundColor?.resolve(const <WidgetState>{});
    }

    expect(doneColor(), isNotNull);
    expect(buzzes, 1);
    final first = doneColor();
    clock = clock.add(const Duration(milliseconds: 250));
    await tester.pump();
    expect(doneColor(), isNot(first));
    expect(buzzes, 1);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor,
      const Color(0xFFA8E6C3),
    );
  });

  testWidgets('the noisemaker and the menu share one vibrate setting', (
    tester,
  ) async {
    var buzzes = 0;
    final previous = buzzPhone;
    buzzPhone = () {
      buzzes += 1;
      return Future<void>.value();
    };
    addTearDown(() => buzzPhone = previous);

    var clock = DateTime(2026, 11, 25, 8);
    final model = await start(
      tester,
      now: () => clock,
      size: const Size(390, 1400),
    );
    await openMovement(tester, 'Ankle stretch');
    await scrollTo(tester, find.text('Start exercise'));
    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      tester.getTopRight(find.text('Set 1 of 2')).dx,
      lessThan(tester.getTopLeft(find.byKey(const Key('session-vibrate'))).dx),
    );
    expect(find.byKey(const Key('vibrate-off')), findsNothing);

    await tester.tap(find.byKey(const Key('session-vibrate')));
    await tester.pump();
    expect(model.vibrate, isFalse);
    expect(find.byKey(const Key('vibrate-off')), findsOneWidget);

    clock = clock.add(const Duration(seconds: 30));
    await tester.pump();
    expect(buzzes, 0);
    expect(find.byKey(const Key('set-ready')), findsOneWidget);
  });

  testWidgets('rest stays at zero, can grow by 30s, and leaving logs nothing', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    final model = await start(
      tester,
      now: () => clock,
      size: const Size(390, 1400),
    );
    await openMovement(tester, 'Ankle stretch');
    await scrollTo(tester, find.text('Start exercise'));
    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byKey(const Key('set-done')));
    await tester.pump();
    expect(find.text('Rest'), findsOneWidget);
    expect(find.text('0:30'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    final elapsed = tester.widget<Text>(find.byKey(const Key('rest-elapsed')));
    expect(elapsed.style!.color!.a, lessThan(0.6));

    clock = clock.add(const Duration(milliseconds: 500));
    await tester.pump();
    final ring = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(ring.value, closeTo(29.5 / 30, 0.01));

    clock = clock.add(const Duration(seconds: 30, milliseconds: 500));
    await tester.pump();
    expect(find.text('Set 2 of 2'), findsNothing);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.text('0:31'), findsOneWidget);
    expect(find.text('Next set'), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-rest')));
    await tester.pump();
    expect(find.text('0:29'), findsOneWidget);
    expect(find.text('0:31'), findsOneWidget);
    expect(find.text('Skip rest'), findsOneWidget);

    await tester.tap(find.text('Skip rest'));
    await tester.pump();
    expect(find.text('Set 2 of 2'), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    expect(find.text('End exercise?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Save and finish'), findsOneWidget);
    expect(find.text('Discard'), findsOneWidget);
    await tester.tap(find.byKey(const Key('session-discard')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Set 2 of 2'), findsNothing);
    expect(find.text('Start exercise'), findsOneWidget);
    expect(model.completions, isEmpty);
  });

  testWidgets('done at 0 reps keeps the sets already finished', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await openMovement(tester, 'Ankle stretch');
    await scrollTo(tester, find.text('Start exercise'));
    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byKey(const Key('session-reps-remove')));
      await tester.pump();
    }
    await tester.pageBack();
    await tester.pump();
    expect(find.text('Save and finish'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pump();

    await tester.tap(find.byKey(const Key('set-done')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Ankle stretch done'), findsNothing);
    expect(find.text('Start exercise'), findsOneWidget);
    expect(model.completions, isEmpty);

    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('set-done')));
    await tester.pump();
    await tester.tap(find.text('Skip rest'));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byKey(const Key('session-reps-remove')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('set-done')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1 set · 30 s'), findsOneWidget);
    expect(model.completions.single.setReps, [30]);

    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump(const Duration(milliseconds: 2000));
  });

  testWidgets('the back arrow can save the set on screen', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await openMovement(tester, 'Ankle stretch');
    await scrollTo(tester, find.text('Start exercise'));
    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byKey(const Key('session-reps-add')));
    await tester.tap(find.byKey(const Key('session-reps-add')));
    await tester.pump();
    await tester.pageBack();
    await tester.pump();
    await tester.tap(find.text('Save and finish'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1 set · 40 s'), findsOneWidget);
    expect(model.completions.single.setReps, [40]);

    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump(const Duration(milliseconds: 2000));
  });

  testWidgets('each set keeps its own rep count', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await openMovement(tester, 'Ankle stretch');
    await scrollTo(tester, find.text('Start exercise'));
    await tester.tap(find.text('Start exercise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byKey(const Key('session-reps-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('set-done')));
    await tester.pump();
    await tester.tap(find.text('Skip rest'));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('session-reps-add')));
    }
    await tester.pump();
    await tester.tap(find.byKey(const Key('set-done')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('2 sets · 35 s, 45 s'), findsOneWidget);
    expect(model.completions.single.setReps, [35, 45]);

    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump(const Duration(milliseconds: 2000));
  });

  testWidgets('a sets override can return to the default', (tester) async {
    final model = await start(tester);
    await tester.tap(find.text('Arch roll'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.byKey(const Key('sets-add')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(const Key('sets-add')));
    await tester.pump();
    expect(model.findExercise('arch-roll')!.setsOverride, 2);

    await tester.scrollUntilVisible(
      find.text('Revert to defaults'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Revert to defaults'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('revert-defaults-confirm')));
    await tester.pump();
    expect(model.findExercise('arch-roll')!.setsOverride, isNull);
    expect(model.findExercise('arch-roll')!.starred, isTrue);
  });

  testWidgets('tapping a body part opens its list and an empty back region', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.text('Body'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Feet').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Arch roll'), findsOneWidget);
    expect(find.byKey(const Key('area-chip-feet')), findsOneWidget);
    expect(find.text('Showing Feet.'), findsOneWidget);
    expect(find.byType(BodyFigure), findsNothing);

    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.widgetWithText(AppBar, 'Toe flex'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('exercise-title'))).data,
      'Toe flex',
    );

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Back'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Upper back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('No movements match.'), findsOneWidget);
    expect(find.byType(BodyFigure), findsNothing);
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Finder feet() => find.bySemanticsLabel('Feet').first;

  testWidgets('opening a body part covers the figure and back returns', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.text('Body'));
    await settle(tester);
    final before = tester.getSize(find.byType(BodyFigure));

    await tester.tap(feet());
    await settle(tester);
    expect(find.byKey(const Key('area-chip-feet')), findsOneWidget);
    expect(find.byType(BodyFigure), findsNothing);

    await tester.pageBack();
    await settle(tester);
    expect(find.byType(BodyFigure), findsOneWidget);
    expect(tester.getSize(find.byType(BodyFigure)), before);
  });

  testWidgets('hover previews movements, starred first, and click selects', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(1280, 800));
    await model.setStarred(testCatalog.byId('arch-roll'), false);
    await tester.tap(find.text('Body'));
    await tester.pump();
    expect(
      find.text('Point at a body part to see its movements.'),
      findsOneWidget,
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final feet = find.bySemanticsLabel('Feet').first;
    await mouse.moveTo(tester.getCenter(feet));
    await tester.pump();

    expect(find.text('Click to choose'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Toe flex')).dy,
      lessThan(tester.getTopLeft(find.text('Arch roll')).dy),
    );
    expect(
      find.ancestor(
        of: find.text('Toe flex'),
        matching: find.byType(IgnorePointer),
      ),
      findsWidgets,
    );
    expect(find.byTooltip('Unstar'), findsNothing);

    final before = tester.getSize(find.byType(BodyFigure));
    await mouse.down(tester.getCenter(feet));
    await mouse.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Click to choose'), findsNothing);
    expect(find.byKey(const Key('area-chip-feet')), findsOneWidget);
    expect(find.byType(BodyFigure), findsNothing);
    expect(find.byTooltip('Unstar'), findsWidgets);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.byType(BodyFigure), findsOneWidget);
    expect(tester.getSize(find.byType(BodyFigure)), before);
    expect(
      find.text('Point at a body part to see its movements.'),
      findsOneWidget,
    );
  });

  testWidgets('Front sits above Back left of the feet, and All is centered', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.text('Body'));
    await settle(tester);

    final front = tester.getRect(find.text('Front'));
    final back = tester.getRect(find.text('Back'));
    final feet = find.bySemanticsLabel('Feet');
    var footLeft = tester.getRect(feet.at(0)).left;
    for (var i = 1; i < feet.evaluate().length; i++) {
      final next = tester.getRect(feet.at(i)).left;
      if (next < footLeft) footLeft = next;
    }
    final figure = tester.getRect(find.byType(BodyFigure));
    final all = tester.getRect(find.bySemanticsLabel('All'));
    final whole = tester.getRect(find.bySemanticsLabel('Whole-body'));

    expect(front.center.dy, lessThan(back.center.dy));
    expect((front.center.dx - back.center.dx).abs(), lessThan(4));
    expect(front.right, lessThan(footLeft));
    expect(back.bottom, greaterThan(figure.center.dy));
    expect(all.center.dx, closeTo(figure.center.dx, 4));
    expect(all.top, greaterThan(figure.bottom));
    expect(all.height, greaterThan(whole.height * 1.4));
  });

  testWidgets('All lists every movement and filters by name', (tester) async {
    await start(tester);
    await tester.tap(find.text('Body'));
    await settle(tester);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Arch roll'), findsNothing);
    expect(find.text('Small shoulder circles'), findsNothing);

    await tester.tap(find.bySemanticsLabel('All'));
    await settle(tester);
    expect(find.byType(BodyFigure), findsNothing);
    expect(find.text('Showing every exercise.'), findsOneWidget);
    expect(find.text('Arch roll'), findsOneWidget);
    expect(find.text('Small shoulder circles'), findsOneWidget);
    expect(find.byKey(const Key('movement-search')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('movement-search')),
      'ShOuLdEr',
    );
    await tester.pump();
    expect(find.text('Small shoulder circles'), findsOneWidget);
    expect(find.text('Arch roll'), findsNothing);
    expect(find.text('Large arm circles'), findsNothing);

    await tester.enterText(find.byKey(const Key('movement-search')), 'zzzz');
    await tester.pump();
    expect(find.text('No movements match.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('movement-search')), '');
    await tester.pump();
    expect(find.text('Arch roll'), findsOneWidget);
    expect(find.text('Small shoulder circles'), findsOneWidget);
    expect(find.text('No movements match.'), findsNothing);
  });

  testWidgets('the search button and handle open every exercise', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.text('Body'));
    await settle(tester);

    await tester.tap(find.byKey(const Key('body-search')));
    await settle(tester);
    expect(find.byType(BodyFigure), findsNothing);
    expect(find.text('Arch roll'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('movement-search')))
          .focusNode
          ?.hasFocus,
      isTrue,
    );

    await tester.pageBack();
    await settle(tester);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('exercise-handle')));
    await settle(tester);
    expect(find.byType(BodyFigure), findsNothing);
    expect(find.byKey(const Key('area-chip-feet')), findsNothing);
  });

  testWidgets('a starred row is green, a passed row is grey, and filters mix', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.text('Body'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('All'));
    await settle(tester);

    ListTile tile(String name) =>
        tester.widget<ListTile>(find.widgetWithText(ListTile, name));
    final liked = movementMarkColor(
      tester.element(find.text('Toe flex')),
      starred: true,
      passed: false,
    );
    final skipped = movementMarkColor(
      tester.element(find.text('Toe flex')),
      starred: false,
      passed: true,
    );
    expect(tile('Toe flex').tileColor, liked);
    final list = find.descendant(
      of: find.byKey(const Key('exercise-list')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Arch dome'),
      300,
      scrollable: list,
    );
    expect(tile('Arch dome').tileColor, isNull);
    await tester.scrollUntilVisible(
      find.text('Arch roll'),
      300,
      scrollable: list,
    );

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Arch roll'),
        matching: find.byTooltip('Pass'),
      ),
    );
    await tester.pump();
    expect(tile('Arch roll').tileColor, skipped);
    expect(find.text('Passed. It is grey and off Working.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('exercise-filter')));
    await tester.pumpAndSettle();
    final filters = find.descendant(
      of: find.byKey(const Key('exercise-filter-list')),
      matching: find.byType(Scrollable),
    );
    await tester.tap(find.byKey(const Key('filter-area-shoulders')));
    await tester.scrollUntilVisible(
      find.byKey(const Key('filter-area-feet')),
      200,
      scrollable: filters,
    );
    await tester.tap(find.byKey(const Key('filter-area-feet')));
    await tester.scrollUntilVisible(
      find.byKey(const Key('filter-mark-starred')),
      200,
      scrollable: filters,
    );
    await tester.tap(find.byKey(const Key('filter-mark-starred')));
    await tester.pump();
    Navigator.of(
      tester.element(find.byKey(const Key('exercise-filter'))),
    ).pop();
    await tester.pumpAndSettle();

    expect(find.text('Toe flex'), findsOneWidget);
    expect(find.text('Small shoulder circles'), findsOneWidget);
    expect(find.text('Arch roll'), findsNothing);
    expect(find.text('Arch dome'), findsNothing);
    expect(find.byKey(const Key('area-chip-feet')), findsOneWidget);
    expect(find.byKey(const Key('area-chip-shoulders')), findsOneWidget);
  });

  testWidgets('hovering All does not preview the catalog', (tester) async {
    await start(tester, size: const Size(1280, 800));
    await tester.tap(find.text('Body'));
    await tester.pump();
    expect(find.text('Arch roll'), findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.bySemanticsLabel('All')));
    await tester.pump();
    expect(find.text('Arch roll'), findsNothing);
    expect(
      find.text('Point at a body part to see its movements.'),
      findsOneWidget,
    );

    await tester.tap(find.bySemanticsLabel('All'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Arch roll'), findsOneWidget);
    expect(find.text('Small shoulder circles'), findsOneWidget);
  });

  testWidgets('skipping a review writes nothing', (tester) async {
    final store = MemoryMendingStore(
      StoreData(
        initialized: true,
        exercises: seedExercises(testCatalog),
        completions: [
          Completion(
            user: currentUser,
            movementId: 'toe-flex',
            completedAt: DateTime(2026, 11, 24, 9),
            sets: 1,
            reps: 10,
          ),
        ],
        reviews: const [],
        skippedReviewSession: null,
      ),
    );
    final model = await start(
      tester,
      initial: await _snapshot(store),
      now: () => DateTime(2026, 11, 25, 8),
    );
    expect(find.text('Last time'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Last time'), findsNothing);
    expect(model.reviews, isEmpty);
    expect(model.skippedReviewSession, '2026-11-24');
  });

  testWidgets('saving a review keeps the sensation and the completion time', (
    tester,
  ) async {
    final completedAt = DateTime(2026, 11, 24, 9);
    final model = await start(
      tester,
      initial: StoreData(
        initialized: true,
        exercises: seedExercises(testCatalog),
        completions: [
          Completion(
            user: currentUser,
            movementId: 'toe-flex',
            completedAt: completedAt,
            sets: 1,
            reps: 10,
          ),
        ],
        reviews: const [],
        skippedReviewSession: null,
      ),
      now: () => DateTime(2026, 11, 25, 8),
    );
    await tester.tap(find.text('Fine'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final review = model.reviews.single;
    expect(review.movementId, 'toe-flex');
    expect(review.area, BodyArea.feet);
    expect(review.sensation, Sensation.fine);
    expect(review.exercisedAt.isAtSameMomentAs(completedAt), isTrue);
    expect(model.completions, hasLength(1));
  });
}

Future<StoreData> _snapshot(MemoryMendingStore store) => store.load();
