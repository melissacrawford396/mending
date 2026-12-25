import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/catalog.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/alert_mode.dart';
import 'package:mending/domain/body_area.dart';
import 'package:mending/domain/completion.dart';
import 'package:mending/domain/effective.dart';
import 'package:mending/domain/home_tab.dart';
import 'package:mending/domain/text_size.dart';
import 'package:mending/domain/movement_type.dart';
import 'package:mending/domain/my_exercise.dart';
import 'package:mending/domain/profile.dart';
import 'package:mending/domain/routine.dart';
import 'package:mending/domain/sensation.dart';
import 'package:mending/domain/session_plan.dart';
import 'package:mending/main.dart';
import 'package:mending/state/app_model.dart';
import 'package:mending/state/mending_scope.dart';
import 'package:mending/ui/area_movements.dart';
import 'package:mending/ui/body_area_icon.dart';
import 'package:mending/data/buzz.dart';
import 'package:mending/ui/celebration_page.dart';
import 'package:mending/ui/body_figure.dart';
import 'package:mending/ui/movement_visual_view.dart';
import 'package:mending/ui/movement_page.dart';
import 'package:mending/ui/routine_marks.dart';
import 'package:mending/ui/routine_row.dart';
import 'package:mending/ui/session_page.dart';
import 'package:mending/ui/theme.dart';

import 'test_catalog.dart';

/// Routines created in the test. The seeded Hip circuit is left out.
List<Routine> madeRoutines(AppModel model) => [
  for (final routine in model.routines)
    if (routine.id != hipCircuitRoutineId) routine,
];

/// After Add, the editor asks where the new rows go. Most tests append.
Future<void> placeAtBottom(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('place-at-bottom')));
  await tester.pumpAndSettle();
}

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
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return model;
  }

  testWidgets('starred movements start ready', (tester) async {
    await start(tester);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Exercises'), findsOneWidget);
    expect(find.text('Working'), findsNothing);
    expect(find.text('Body'), findsNothing);
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    await tester.tap(find.text('Exercises'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (final name in const [
      'Arch roll',
      'Toe flex',
      'Small shoulder circles',
      'Large arm circles',
      'Ankle stretch',
    ]) {
      await revealExercise(tester, name);
      expect(find.text(name), findsOneWidget);
    }
    expect(find.textContaining('Ready'), findsNothing);
  });

  testWidgets('the info page shows the clip, the description, and routines', (
    tester,
  ) async {
    await start(
      tester,
      now: () => DateTime(2026, 11, 25, 8),
      size: const Size(390, 1400),
    );
    await openMovement(tester, 'Arch roll');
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
    expect(find.text('Equipment'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(MovementPage),
        matching: find.byTooltip('Feet'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('add-to-routine')), findsOneWidget);
    expect(find.text('Not in a routine yet.'), findsOneWidget);
    expect(find.text('Mark done'), findsNothing);
    expect(find.text('Sets'), findsNothing);
    expect(find.text('Frequency'), findsNothing);
  });

  testWidgets('a listed routine sits in from the heading', (tester) async {
    await start(tester, size: const Size(390, 1600));
    await openMovement(tester, 'Fire hydrant');
    final page = find.byType(MovementPage);
    final heading = find.descendant(of: page, matching: find.text('Routines'));
    final name = find.descendant(of: page, matching: find.text('Hip circuit'));
    await tester.scrollUntilVisible(
      name,
      200,
      scrollable: find.descendant(of: page, matching: find.byType(Scrollable)),
    );
    expect(tester.getTopLeft(name).dx, tester.getTopLeft(heading).dx);
    final style = tester.widget<Text>(name).style;
    expect(style?.fontSize, 16);
    expect(style?.fontWeight, FontWeight.w400);
  });

  testWidgets('equipment sits below the description', (tester) async {
    await start(
      tester,
      now: () => DateTime(2026, 11, 25, 8),
      size: const Size(390, 1400),
    );
    await openMovement(tester, 'Dumbbell Bench Press');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final description = tester.getTopLeft(
      find.textContaining('pressing toward the ceiling'),
    );
    final bullet = tester.getTopLeft(find.text('• Dumbbells'));
    final add = tester.getTopLeft(find.byKey(const Key('add-to-routine')));
    expect(find.text('Equipment'), findsOneWidget);
    expect(description.dy, lessThan(bullet.dy));
    expect(bullet.dy, lessThan(add.dy));
  });

  testWidgets('a finished session leaves the celebration on its own', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 1400));
    await startExercise(tester, 'Arch roll');
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Arch roll done'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 3900));
    expect(find.text('Arch roll done'), findsOneWidget);
    expect(find.text('Back to list'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Arch roll done'), findsNothing);
    expect(find.text('Back to list'), findsNothing);
  });

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
  }

  testWidgets('the title sits above the clip and the description', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 2000));
    await openMovement(tester, 'Arch roll');
    final title = tester.getTopLeft(find.byKey(const Key('exercise-title')));
    final description = tester.getTopLeft(find.textContaining('lacrosse ball'));
    final add = tester.getTopLeft(find.byKey(const Key('add-to-routine')));
    expect(
      tester.getBottomLeft(find.byKey(const Key('exercise-title'))).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(MovementVisualView)).dy),
    );
    expect(
      title.dy,
      lessThan(tester.getTopLeft(find.byType(MovementVisualView)).dy),
    );
    expect(
      tester.getBottomLeft(find.byType(MovementVisualView)).dy,
      lessThan(description.dy),
    );
    expect(description.dy, lessThan(add.dy));
    expect(add.dy, lessThan(tester.getTopLeft(find.text('Routines')).dy));
    expect(find.text('Mark done'), findsNothing);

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
    await tester.tap(find.text('Exercises'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    final scrollable = find.byType(Scrollable).last;
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));
    final gesture = await tester.startGesture(tester.getCenter(scrollable));
    // The first move has to clear the touch slop or the list never takes the drag.
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    // Step the drag so the lazy list lays out the tail before the overscroll.
    var guard = 0;
    while (position.pixels < position.maxScrollExtent && guard < 40) {
      await gesture.moveBy(const Offset(0, -240));
      await tester.pump();
      guard++;
    }
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump();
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
    expect(position.pixels, lessThan(held - 4));
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(position.maxScrollExtent, 0.5));
  });

  testWidgets('changing a routine to twice a day clears its timer', (
    tester,
  ) async {
    final clock = DateTime(2026, 11, 25, 18);
    await start(
      tester,
      now: () => clock,
      size: const Size(390, 1400),
      initial: StoreData(
        initialized: true,
        exercises: seedExercises(testCatalog),
        completions: [
          Completion(
            user: melissaProfileId,
            movementId: 'ankle-stretch',
            completedAt: clock.subtract(const Duration(hours: 9)),
            sets: 1,
            reps: 30,
          ),
        ],
        reviews: const [],
        skippedReviewSession: null,
        routines: [
          Routine(
            id: 'slow',
            name: 'Slow',
            frequencyDays: 2,
            slots: [
              RoutineSlot.exercise(id: 's1', movementId: 'ankle-stretch'),
            ],
          ),
          Routine(
            id: 'often',
            name: 'Often',
            frequencyDays: 2,
            slots: [
              RoutineSlot.exercise(id: 's2', movementId: 'ankle-stretch'),
            ],
          ),
        ],
      ),
    );

    await tester.tap(find.byKey(const Key('routine-often')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-done-0')), findsOneWidget);

    await tester.tap(find.byKey(const Key('routine-cooldown')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-cooldown-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-done-0')), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-slow')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-done-0')), findsOneWidget);
  });

  testWidgets(
    'a routine shows its stars and lines the arrow up with the icons',
    (tester) async {
      final clock = DateTime(2026, 11, 25, 8);
      List<DateTime> finishes(int count) {
        return [
          for (var day = count + 1; day >= 2; day--)
            clock.subtract(Duration(days: day)),
        ];
      }

      await start(
        tester,
        now: () => clock,
        size: const Size(390, 1400),
        initial: StoreData(
          initialized: true,
          exercises: seedExercises(testCatalog),
          completions: const [],
          reviews: const [],
          skippedReviewSession: null,
          routines: [
            Routine(
              id: 'ranked',
              name: 'Ranked',
              slots: [
                RoutineSlot.exercise(id: 's1', movementId: 'ankle-stretch'),
              ],
              playedAt: finishes(12),
            ),
            Routine(
              id: 'four',
              name: 'Four',
              slots: [
                RoutineSlot.exercise(id: 's4', movementId: 'ankle-stretch'),
              ],
              playedAt: finishes(30),
            ),
            Routine(
              id: 'five',
              name: 'Five',
              slots: [
                RoutineSlot.exercise(id: 's5', movementId: 'ankle-stretch'),
              ],
              playedAt: finishes(52),
            ),
            Routine(
              id: 'fresh',
              name: 'Fresh',
              slots: [
                RoutineSlot.exercise(id: 's2', movementId: 'ankle-stretch'),
              ],
            ),
          ],
        ),
      );

      Finder starsOf(String id) {
        return find.descendant(
          of: find.byKey(Key('routine-rank-$id')),
          matching: find.byIcon(Icons.star_rounded),
        );
      }

      expect(starsOf('ranked'), findsNWidgets(3));
      expect(starsOf('four'), findsNWidgets(4));
      expect(starsOf('five'), findsNWidgets(5));
      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byKey(const Key('routine-rank-ranked'))).label,
        contains('3 stars, 12 times'),
      );
      handle.dispose();
      expect(find.byKey(const Key('routine-rank-fresh')), findsNothing);

      final rankedStars = tester.getRect(
        find.byKey(const Key('routine-rank-ranked')),
      );
      expect(rankedStars.width, greaterThan(39));
      expect(rankedStars.width, lessThanOrEqualTo(52));
      final pill = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byKey(const Key('routine-rank-ranked')),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(pill.decoration, isA<ShapeDecoration>());
      expect((pill.decoration as ShapeDecoration).shape, isA<StadiumBorder>());

      final fourRects = [
        for (final element in starsOf('four').evaluate())
          tester.getRect(find.byWidget(element.widget)),
      ];
      fourRects.sort((a, b) => a.top.compareTo(b.top));
      expect(fourRects.first.bottom, lessThanOrEqualTo(fourRects[1].top + 1));
      expect(
        fourRects.first.center.dx,
        closeTo((fourRects[1].center.dx + fourRects.last.center.dx) / 2, 1),
      );

      final fiveRects = [
        for (final element in starsOf('five').evaluate())
          tester.getRect(find.byWidget(element.widget)),
      ];
      fiveRects.sort((a, b) {
        final byTop = a.top.compareTo(b.top);
        return byTop != 0 ? byTop : a.left.compareTo(b.left);
      });
      expect(fiveRects[1].bottom, lessThanOrEqualTo(fiveRects[2].top + 1));
      expect(
        (fiveRects[0].center.dx + fiveRects[1].center.dx) / 2,
        closeTo((fiveRects[2].center.dx + fiveRects[4].center.dx) / 2, 1),
      );

      final arrow = tester.getRect(
        find.byKey(const Key('routine-open-ranked')),
      );
      final marks = tester.getRect(
        find.byKey(const Key('routine-marks-ranked')),
      );
      expect(arrow.center.dy, greaterThanOrEqualTo(marks.top));
      expect(arrow.center.dy, lessThanOrEqualTo(marks.bottom));
      expect(arrow.left, greaterThanOrEqualTo(marks.right + 8));
    },
  );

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
            user: melissaProfileId,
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
    await startExercise(tester, 'Ankle stretch');

    expect(find.text('0:00'), findsOneWidget);
    expect(find.text('Target 0:30'), findsOneWidget);
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Ankle stretch done'), findsOneWidget);
    expect(model.completions, hasLength(2));
    expect(model.completions.last.movementId, 'ankle-stretch');
    expect(model.completions.last.sets, 1);
    expect(model.completions.last.setReps, [30]);
    expect(find.text('Back to list'), findsOneWidget);

    await tester.tap(find.text('Back to list'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('Ankle stretch done'), findsNothing);
    expect(model.justCompletedId, isNull);
    expect(find.text('Ankle stretch'), findsWidgets);
  });

  testWidgets('hip circuit plays the right side first', (tester) async {
    await start(tester, size: const Size(390, 1600));
    await tester.tap(find.text('Hip circuit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Fire hydrant'), findsOneWidget);
    expect(find.text('Right side'), findsOneWidget);
    expect(find.text('Rest'), findsNothing);
    expect(find.text('Target 0:10'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Rest'), findsNothing);
    expect(find.text('Knee circle'), findsOneWidget);
    expect(find.text('Right side'), findsOneWidget);
  });

  testWidgets('turning time off counts reps', (tester) async {
    await start(tester, size: const Size(390, 1600));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-type-reps')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('slot-duration')),
        matching: find.text('10'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('slot-duration')),
        matching: find.text('10'),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('slot-reps-field')), findsOneWidget);
    await tester.tap(find.byKey(const Key('slot-reps-edit')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Target 10'), findsOneWidget);
    expect(find.byKey(const Key('set-elapsed')), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.byKey(const Key('set-ready')), findsNothing);
  });

  testWidgets('a type switch keeps separate time and reps', (tester) async {
    await start(tester, size: const Size(390, 1600));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.text('Ankle stretch'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('slot-duration')),
        matching: find.text('30 s'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('slot-type-reps')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('slot-reps-pill')),
        matching: find.text('10'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('slot-reps-edit')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('slot-reps-field')), '15');
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-reps-edit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-type-time')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('slot-duration')),
        matching: find.text('30 s'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('slot-duration-seconds')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('35 s').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-type-reps')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('slot-reps-pill')),
        matching: find.text('15'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('slot-type-time')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('slot-duration')),
        matching: find.text('35 s'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the slot editor pads its labels and follows the text size', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.text('Ankle stretch'));
    await tester.pumpAndSettle();

    final sheet = find.ancestor(
      of: find.byKey(const Key('slot-duration')),
      matching: find.byType(SingleChildScrollView),
    );
    expect(
      tester.widget<SingleChildScrollView>(sheet).padding,
      const EdgeInsets.all(16),
    );

    double fontSize(Finder finder) {
      return tester.widget<Text>(finder).style?.fontSize ?? -1;
    }

    final name = find.descendant(
      of: sheet,
      matching: find.text('Ankle stretch'),
    );
    final length = find.descendant(
      of: find.byKey(const Key('slot-duration-minutes')),
      matching: find.text('0 m'),
    );
    expect(fontSize(name), 22);
    expect(fontSize(find.text('Type')), 18);
    expect(fontSize(find.text('Duration')), 18);
    expect(fontSize(length), 18);
    expect(fontSize(find.text('Time')), 18);
    expect(
      tester.getSize(find.text('Duration')).height,
      tester.getSize(find.text('Type')).height,
    );

    final nameHeight = tester.getSize(name).height;
    final typeHeight = tester.getSize(find.text('Type')).height;
    final lengthHeight = tester.getSize(length).height;
    await model.setTextSize(textSizeScales.length - 1);
    await tester.pump();
    expect(tester.getSize(name).height, greaterThan(nameHeight));
    expect(tester.getSize(find.text('Type')).height, greaterThan(typeHeight));
    expect(tester.getSize(length).height, greaterThan(lengthHeight));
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
    await startExercise(tester, 'Ankle stretch');
    expect(find.byKey(const Key('set-ready')), findsNothing);

    clock = clock.add(const Duration(seconds: 30));
    await tester.pump();
    expect(find.byKey(const Key('set-ready')), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
    expect(scaffold.backgroundColor, paletteHoldLightBackground);

    Color? doneColor() {
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('session-next')),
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
      paletteHoldLightBackground,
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
    await startExercise(tester, 'Ankle stretch');

    final heading = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.data == 'Ankle stretch' &&
          widget.style?.fontSize == 28,
    );
    expect(
      tester.getTopLeft(heading).dx,
      lessThan(tester.getTopLeft(find.byKey(const Key('session-vibrate'))).dx),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('session-vibrate'))).dy,
      greaterThan(tester.getTopLeft(heading).dy),
    );
    expect(
      tester.getCenter(find.byKey(const Key('session-vibrate'))).dy,
      closeTo(
        tester.getCenter(find.byKey(const Key('session-set-line'))).dy,
        8,
      ),
    );
    expect(find.byKey(const Key('vibrate-off')), findsNothing);
    expect(model.alert, AlertMode.vibrate);

    await tester.tap(find.byKey(const Key('session-vibrate')));
    await tester.pump();
    expect(model.alert, AlertMode.sound);
    expect(find.byKey(const Key('vibrate-off')), findsNothing);

    await tester.tap(find.byKey(const Key('session-vibrate')));
    await tester.pump();
    expect(model.alert, AlertMode.off);
    expect(find.byKey(const Key('vibrate-off')), findsOneWidget);

    clock = clock.add(const Duration(seconds: 30));
    await tester.pump();
    expect(buzzes, 0);
    expect(find.byKey(const Key('set-ready')), findsOneWidget);
  });

  testWidgets(
    'rest stays at zero, can change by 5s, and leaving logs nothing',
    (tester) async {
      var clock = DateTime(2026, 11, 25, 8);
      final model = await start(
        tester,
        now: () => clock,
        size: const Size(390, 1400),
      );
      await startExercise(
        tester,
        'Ankle stretch',
        rest: true,
        celebrate: false,
      );

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      expect(find.text('Rest'), findsNWidgets(2));
      expect(find.text('0:00'), findsOneWidget);
      expect(find.byKey(const Key('session-previous')), findsOneWidget);

      clock = clock.add(const Duration(milliseconds: 500));
      await tester.pump();
      double ring() => tester
          .widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          )
          .value!;
      expect(ring(), closeTo(0.5 / 30, 0.02));

      clock = clock.add(const Duration(seconds: 31));
      await tester.pump();
      expect(find.text('0:31'), findsOneWidget);
      expect(ring(), closeTo(1, 0.01));

      expect(
        tester.widget<Text>(find.byKey(const Key('rest-target'))).data,
        'Target 0:30',
      );
      await tester.tap(find.byKey(const Key('add-rest')));
      await tester.pump();
      expect(find.text('0:31'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('rest-target'))).data,
        'Target 0:35',
      );
      expect(ring(), closeTo(31.5 / 35, 0.02));
      await tester.tap(find.byKey(const Key('remove-rest')));
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('rest-target'))).data,
        'Target 0:30',
      );
      expect(ring(), closeTo(1, 0.01));

      await tester.pageBack();
      await tester.pump();
      expect(find.text('End exercise?'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Save and finish'), findsOneWidget);
      expect(find.text('Discard'), findsOneWidget);
      await tester.tap(find.byKey(const Key('session-discard')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Rest'), findsNothing);
      expect(find.text('Add to routine'), findsOneWidget);
      expect(model.completions, isEmpty);
    },
  );

  testWidgets('a step clock pauses and resumes from the stored time', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await startExercise(tester, 'Ankle stretch', rest: true, celebrate: false);
    expect(find.byKey(const Key('session-previous')), findsNothing);

    clock = clock.add(const Duration(seconds: 15));
    await tester.pump();
    expect(find.text('0:15'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Rest'), findsNWidgets(2));
    expect(find.text('0:00'), findsOneWidget);

    clock = clock.add(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('0:05'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-previous')));
    await tester.pump();
    expect(find.text('End exercise?'), findsNothing);
    expect(find.text('Rest'), findsNothing);
    expect(find.text('0:15'), findsOneWidget);

    clock = clock.add(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('0:18'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Rest'), findsNWidgets(2));
    expect(find.text('0:05'), findsOneWidget);

    clock = clock.add(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('0:07'), findsOneWidget);
  });

  testWidgets(
    'a routine rest returns to the exercise and the clock keeps going',
    (tester) async {
      var clock = DateTime(2026, 11, 25, 8);
      final model = await start(
        tester,
        now: () => clock,
        size: const Size(390, 1400),
      );
      await tester.tap(find.byKey(const Key('make-routine')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const Key('add-routine-slot')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ankle stretch'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('add-picked')));
      await tester.pumpAndSettle();
      await placeAtBottom(tester);
      await tester.tap(find.byKey(const Key('add-routine-rest')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('routine-play')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.descendant(
          of: find.byType(SessionPage),
          matching: find.text('Ankle stretch'),
        ),
        findsOneWidget,
      );

      clock = clock.add(const Duration(seconds: 9));
      await tester.pump();
      expect(find.text('0:09'), findsOneWidget);

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Rest'), findsWidgets);
      expect(model.completions, isEmpty);

      clock = clock.add(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('0:03'), findsOneWidget);
      await tester.tap(find.byKey(const Key('session-previous')));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(SessionPage),
          matching: find.text('Ankle stretch'),
        ),
        findsOneWidget,
      );
      expect(find.text('0:09'), findsOneWidget);
      expect(model.completions, isEmpty);

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      expect(find.text('Rest'), findsWidgets);
      expect(find.text('0:03'), findsOneWidget);
    },
  );

  testWidgets('done at 0 reps keeps the sets already finished', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await startExercise(tester, 'Ankle stretch');

    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byKey(const Key('session-reps-remove')));
      await tester.pump();
    }
    await tester.pageBack();
    await tester.pump();
    expect(find.text('Save and finish'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pump();

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Ankle stretch done'), findsNothing);
    expect(find.text('Add to routine'), findsOneWidget);
    expect(model.completions, isEmpty);

    await pushExerciseSession(tester);
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1 set · 30 s'), findsOneWidget);
    expect(model.completions.single.setReps, [30]);

    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump(const Duration(milliseconds: 2000));
  });

  testWidgets('the back arrow can save the set on screen', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await startExercise(tester, 'Ankle stretch');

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
    await startExercise(tester, 'Ankle stretch');

    await tester.tap(find.byKey(const Key('session-reps-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1 set · 35 s'), findsOneWidget);
    expect(model.completions.single.setReps, [35]);

    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump(const Duration(milliseconds: 2000));
  });

  testWidgets('the info page does not edit sets', (tester) async {
    await start(tester);
    await openMovement(tester, 'Arch roll');
    expect(find.byKey(const Key('sets-add')), findsNothing);
    expect(find.byKey(const Key('add-to-routine')), findsOneWidget);
    expect(find.text('Revert to default settings'), findsNothing);
  });

  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
  }

  Future<void> openBodyFold(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('exercise-filter')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('body-fold')),
      200,
      scrollable: find.descendant(
        of: find.byKey(const Key('exercise-filter-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(const Key('body-fold')));
    await tester.pumpAndSettle();
  }

  testWidgets('the exercise picker searches and the body fold filters', (
    tester,
  ) async {
    await start(tester);
    await openPicker(tester);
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

    await tester.enterText(find.byKey(const Key('movement-search')), 'zzzz');
    await tester.pump();
    expect(find.text('No movements match.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('movement-search')), '');
    await tester.pump();
    expect(find.text('Arch roll'), findsOneWidget);

    await openBodyFold(tester);
    expect(find.byType(BodyFigure), findsOneWidget);
    final before = tester.getSize(find.byType(BodyFigure));
    await tester.tap(find.bySemanticsLabel('Feet').first);
    await tester.pump();
    await tester.tap(find.byKey(const Key('body-fold-apply')));
    await tester.pumpAndSettle();
    expect(find.byType(BodyFigure), findsNothing);
    expect(find.byKey(const Key('area-chip-feet')), findsOneWidget);
    expect(find.text('Arch roll'), findsOneWidget);
    expect(find.text('Small shoulder circles'), findsNothing);

    await openBodyFold(tester);
    expect(find.byType(BodyFigure), findsOneWidget);
    expect(tester.getSize(find.byType(BodyFigure)), before);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(BodyFigure), findsNothing);
  });

  testWidgets('an empty back region shows no movements', (tester) async {
    await start(tester);
    await openPicker(tester);
    await openBodyFold(tester);
    await tester.tap(find.text('Back'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Upper back'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('body-fold-apply')));
    await tester.pumpAndSettle();
    expect(find.text('No movements match.'), findsOneWidget);
    expect(find.byType(BodyFigure), findsNothing);
  });

  testWidgets('Front sits above Back and left of the feet', (tester) async {
    await start(tester);
    await openPicker(tester);
    await openBodyFold(tester);

    final front = tester.getRect(find.text('Front'));
    final back = tester.getRect(find.text('Back'));
    final feet = find.bySemanticsLabel('Feet');
    var footLeft = tester.getRect(feet.at(0)).left;
    for (var i = 1; i < feet.evaluate().length; i++) {
      final next = tester.getRect(feet.at(i)).left;
      if (next < footLeft) footLeft = next;
    }
    expect(front.center.dy, lessThan(back.center.dy));
    expect((front.center.dx - back.center.dx).abs(), lessThan(4));
    expect(front.right, lessThan(footLeft));
    expect(
      back.bottom,
      greaterThan(tester.getRect(find.byType(BodyFigure)).center.dy),
    );
  });

  testWidgets('a passed row is grey, and order keys can combine', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 2400));
    await model.setPassed(model.catalog.byId('arch-roll'), true);
    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();

    ListTile tile(String name) =>
        tester.widget<ListTile>(find.widgetWithText(ListTile, name));
    final skipped = movementMarkColor(
      tester.element(find.text('Toe flex')),
      passed: true,
    );
    await tester.scrollUntilVisible(
      find.text('Arch roll'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tile('Arch roll').tileColor, skipped);

    await tester.tap(find.byKey(const Key('exercise-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('order-recentlyDone')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('order-leastRecently')));
    await tester.pump();
    expect(
      tester
          .widget<CheckboxListTile>(find.byKey(const Key('order-recentlyDone')))
          .value,
      isFalse,
    );
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const Key('order-leastRecently')),
          )
          .value,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('order-starred')));
    await tester.pump();
    Navigator.of(
      tester.element(find.byKey(const Key('exercise-filter'))),
    ).pop();
    await tester.pumpAndSettle();
    tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(const Key('exercise-list')),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .jumpTo(0);
    await tester.pump();

    expect(
      tester.getTopLeft(find.text('Toe flex')).dy,
      lessThan(tester.getTopLeft(find.text('Arch roll')).dy),
    );
  });

  testWidgets('checked exercises on the Exercises tab start a routine', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 2400));
    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('make-routine-from-selection')), findsNothing);

    await tester.tap(find.byKey(const Key('pick-arch-roll')));
    await tester.pump();
    expect(
      find.byKey(const Key('make-routine-from-selection')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('pick-toe-flex')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('make-routine-from-selection')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('routine-title')), findsOneWidget);
    expect(madeRoutines(model), hasLength(1));
    expect(
      [for (final slot in madeRoutines(model).single.slots) slot.movementId],
      ['arch-roll', 'toe-flex'],
    );
  });

  testWidgets('leaving Exercises comes back to the top of the list', (
    tester,
  ) async {
    double listOffset() {
      return tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(const Key('exercise-list')),
              matching: find.byType(Scrollable),
            ),
          )
          .position
          .pixels;
    }

    await start(tester, size: const Size(390, 480));
    await openMovement(tester, 'Arch roll');
    expect(find.byType(MovementVisualView), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();
    expect(find.byType(MovementVisualView), findsNothing);
    expect(find.byKey(const Key('movement-search')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('exercise-list')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    expect(listOffset(), greaterThan(0));
    await tester.enterText(find.byKey(const Key('movement-search')), 'toe');
    await tester.pump();

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('movement-search')))
          .controller!
          .text,
      isEmpty,
    );
    expect(listOffset(), 0);
  });

  testWidgets(
    'a routine keeps an exercise and a rest, and quick edit deletes',
    (tester) async {
      final model = await start(tester);
      await tester.tap(find.byKey(const Key('make-routine')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(madeRoutines(model), hasLength(1));
      expect(find.byKey(const Key('routine-title')), findsOneWidget);

      await tester.tap(find.byKey(const Key('add-routine-slot')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Toe flex'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('add-picked')));
      await tester.pumpAndSettle();
      await placeAtBottom(tester);
      expect(madeRoutines(model).single.slots.single.movementId, 'toe-flex');

      await tester.tap(find.byKey(const Key('add-routine-rest')));
      await tester.pumpAndSettle();
      expect(find.text('30s'), findsOneWidget);
      expect(madeRoutines(model).single.slots, hasLength(2));
      expect(find.byKey(const Key('quick-edit')), findsNothing);
      expect(find.byKey(const Key('edit-multiple')), findsOneWidget);
      expect(find.byKey(const Key('slot-select-0')), findsNothing);
      expect(find.byIcon(Icons.drag_indicator), findsWidgets);

      await tester.tap(find.byKey(const Key('edit-multiple')));
      await tester.pump();
      expect(find.byKey(const Key('slot-select-0')), findsOneWidget);
      expect(find.byIcon(Icons.drag_indicator), findsNothing);

      await tester.tap(find.byKey(const Key('slot-select-0')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('selection-delete')));
      await tester.pumpAndSettle();
      expect(find.text('Delete the selected rows?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('delete-cancel')));
      await tester.pumpAndSettle();
      expect(madeRoutines(model).single.slots, hasLength(2));
      await tester.tap(find.byKey(const Key('selection-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Toe flex'), findsNothing);
      expect(madeRoutines(model).single.slots.single.isRest, isTrue);

      await tester.tap(find.byKey(const Key('edit-multiple-close')));
      await tester.pump();
      expect(find.byKey(const Key('edit-multiple')), findsOneWidget);
      expect(find.byKey(const Key('selection-undo')), findsNothing);
      expect(find.byIcon(Icons.drag_indicator), findsOneWidget);
      expect(find.byIcon(Icons.check_box_outline_blank), findsNothing);
    },
  );

  testWidgets('edit multiple selects a row and sets one length', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    await tester.tap(find.byKey(const Key('edit-multiple')));
    await tester.pump();
    final time = tester.getRect(find.byKey(const Key('routine-total')));
    await tester.tapAt(Offset(8, time.center.dy));
    await tester.pump();
    expect(find.byKey(const Key('edit-multiple')), findsOneWidget);
    await tester.tap(find.byKey(const Key('edit-multiple')));
    await tester.pump();
    await tester.tap(
      find.byKey(const Key('routine-total')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(find.byKey(const Key('edit-multiple')), findsOneWidget);
    await tester.tap(find.byKey(const Key('edit-multiple')));
    await tester.pump();
    final close = tester.getCenter(
      find.byKey(const Key('edit-multiple-close')),
    );
    final undo = tester.getRect(find.byKey(const Key('selection-undo')));
    expect(close.dy, lessThan(undo.top));
    expect(close.dx, closeTo(195, 8));
    final selectAll = tester.getRect(find.byKey(const Key('select-all')));
    final first = tester.getRect(find.byKey(const Key('routine-slot-0')));
    final timeLine = tester.getRect(find.byKey(const Key('routine-total')));
    expect(selectAll.bottom, lessThanOrEqualTo(first.top));
    expect(selectAll.left, closeTo(first.left, 8));
    expect(timeLine.center.dx, closeTo(195, 8));

    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    expect(find.byIcon(Icons.check_box), findsOneWidget);
    expect(find.byKey(const Key('slot-duration')), findsNothing);
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    expect(find.byIcon(Icons.check_box), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('selection-edit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('selection-duration')), findsOneWidget);
    await tester.tap(find.byKey(const Key('selection-duration-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('selection-duration-apply')));
    await tester.pumpAndSettle();
    expect(find.text('This changes every selected exercise.'), findsOneWidget);
    expect(madeRoutines(model).single.slots[0].count, isNull);
    await tester.tap(find.byKey(const Key('selection-edit-confirm')));
    await tester.pumpAndSettle();
    final slots = madeRoutines(model).single.slots;
    expect(slots[0].count, 15);
    expect(slots[1].count, 15);
    expect(slots[0].timed, isTrue);
    expect(slots[1].side, isNull);

    await tester.tap(find.byKey(const Key('selection-undo')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots[0].count, isNull);
    expect(madeRoutines(model).single.slots[1].count, isNull);
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    expect(find.byIcon(Icons.check_box), findsNothing);
    await tester.tap(find.byKey(const Key('select-all')));
    await tester.pump();
    expect(find.byIcon(Icons.check_box), findsNWidgets(2));
  });

  testWidgets('a mixed selection waits to choose time or reps', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-type-reps')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-duration-remove')), findsNothing);
    expect(find.byKey(const Key('slot-duration-add')), findsNothing);
    await tester.tap(find.byKey(const Key('slot-reps-edit')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('slot-reps-field')), '5');
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-reps-edit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    await tester.tap(find.byKey(const Key('edit-multiple')));
    await tester.pump();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('selection-edit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('selection-duration')), findsNothing);
    expect(madeRoutines(model).single.slots[0].count, 5);
    expect(madeRoutines(model).single.slots[1].count, isNull);

    await tester.tap(find.byKey(const Key('selection-type-time')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('selection-duration'))).data,
      '0 m, 30 s',
    );
    await tester.tap(find.byKey(const Key('selection-type-reps')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('selection-duration'))).data,
      '5',
    );
    await tester.tap(find.byKey(const Key('selection-duration-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('selection-edit-cancel')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots[1].count, isNull);
    expect(find.byKey(const Key('selection-duration')), findsOneWidget);

    await tester.tap(find.byKey(const Key('selection-duration-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('selection-edit-confirm')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots[0].count, 5);
    expect(madeRoutines(model).single.slots[0].timed, isFalse);
    expect(madeRoutines(model).single.slots[1].count, 5);
    expect(madeRoutines(model).single.slots[1].timed, isFalse);
  });

  testWidgets('a routine plays one set at the saved length', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    expect(find.text('30 s'), findsOneWidget);
    expect(madeRoutines(model).single.slots.single.count, isNull);

    await tester.tap(find.text('Ankle stretch'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-duration')), findsNothing);
    await tester.tap(find.text('Ankle stretch'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-duration-seconds')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('35 s').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.single.count, 35);
    expect(find.text('35 s'), findsOneWidget);
    expect(find.text('Time: 0 m, 35 s'), findsOneWidget);

    final name = madeRoutines(model).single.name;
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('home-list')),
        matching: find.text(name),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.descendant(
        of: find.byType(SessionPage),
        matching: find.text('Ankle stretch'),
      ),
      findsOneWidget,
    );
    expect(find.text('Target 0:35'), findsOneWidget);
  });

  testWidgets('duration dropdowns and the pencil set a hold Play will keep', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.text('Ankle stretch'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('slot-duration-minutes')), findsOneWidget);
    expect(find.byKey(const Key('slot-duration-seconds')), findsOneWidget);
    expect(find.byKey(const Key('slot-duration-add')), findsNothing);
    final typeHeight = tester
        .getSize(find.byKey(const Key('slot-type-time')))
        .height;
    expect(typeHeight, 40);
    expect(
      tester.getSize(find.byKey(const Key('slot-side-both'))).height,
      typeHeight,
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('slot-type-reps'))).dx -
          tester.getTopRight(find.byKey(const Key('slot-type-time'))).dx,
      1,
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('slot-side-left'))).dx -
          tester.getTopRight(find.byKey(const Key('slot-side-both'))).dx,
      1,
    );
    expect(
      tester.getSize(find.byKey(const Key('slot-duration-minutes'))).height,
      typeHeight,
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('slot-type-time'))).dx,
      tester.getTopLeft(find.byKey(const Key('slot-duration-minutes'))).dx,
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('slot-duration-seconds'))).dx -
          tester.getTopRight(find.byKey(const Key('slot-duration-minutes'))).dx,
      1,
    );
    expect(
      tester.getSize(find.byKey(const Key('slot-weight-pill'))).height,
      typeHeight,
    );
    expect(
      tester.getCenter(find.byKey(const Key('slot-length-label'))).dy,
      tester.getCenter(find.byKey(const Key('slot-duration-minutes'))).dy,
    );
    expect(
      tester.getCenter(find.byKey(const Key('slot-weight-label'))).dy,
      tester.getCenter(find.byKey(const Key('slot-weight-pill'))).dy,
    );
    final weightWidth = tester
        .getSize(find.byKey(const Key('slot-weight-pill')))
        .width;
    await tester.tap(find.byKey(const Key('slot-type-reps')));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('slot-length-label'))).dy,
      tester.getCenter(find.byKey(const Key('slot-reps-pill'))).dy,
    );
    expect(
      tester.getSize(find.byKey(const Key('slot-reps-pill'))).width,
      weightWidth,
    );
    expect(
      tester
          .getCenter(
            find.descendant(
              of: find.byKey(const Key('slot-reps-pill')),
              matching: find.text('10'),
            ),
          )
          .dx,
      tester.getCenter(find.byKey(const Key('slot-reps-pill'))).dx,
    );
    await tester.tap(find.byKey(const Key('slot-reps-edit')));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('slot-reps-field')))
          .textAlign,
      TextAlign.center,
    );
    await tester.tap(find.byKey(const Key('slot-reps-edit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-type-time')));
    await tester.pump();
    final minutesMenu = tester.getSize(
      find.byKey(const Key('slot-duration-minutes')),
    );
    await tester.tap(find.byKey(const Key('slot-duration-edit')));
    await tester.pump();
    final minutesField = find.byKey(const Key('slot-duration-minutes-field'));
    final minutesPill = find.byKey(const Key('slot-duration-minutes-pill'));
    expect(tester.getSize(minutesPill), minutesMenu);
    expect(
      find.descendant(of: minutesPill, matching: find.text(' m')),
      findsOneWidget,
    );
    final typedTube = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byKey(const Key('slot-duration-tube')),
        matching: find.byType(DecoratedBox),
      ),
    );
    final typedShape = typedTube.decoration as ShapeDecoration;
    expect((typedShape.shape as StadiumBorder).side.color, mendingBlue);
    await tester.tap(find.byKey(const Key('slot-duration-edit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-duration-minutes')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 m').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-duration-seconds')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15 s').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.single.count, 135);

    await tester.tap(find.text('Ankle stretch'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-duration-edit')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('slot-duration-minutes-field')),
      '0',
    );
    await tester.enterText(
      find.byKey(const Key('slot-duration-seconds-field')),
      '90',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-duration-edit')));
    await tester.pump();
    expect(find.byKey(const Key('slot-duration-minutes-field')), findsNothing);
    expect(find.byKey(const Key('slot-duration-minutes')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('slot-duration')),
        matching: find.text('1 m'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('slot-duration')),
        matching: find.text('30 s'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('slot-duration-edit')));
    await tester.pump();
    await tester.tap(find.text('Duration'));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('slot-duration-minutes-field')), findsNothing);
    expect(find.byKey(const Key('slot-duration-seconds')), findsOneWidget);
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.single.count, 90);

    await tester.tap(find.text('Ankle stretch'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-duration-edit')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('slot-duration-minutes-field')),
      '1000',
    );
    await tester.pump();
    expect(find.byKey(const Key('slot-duration-max')), findsOneWidget);
    expect(find.text('Max value'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('slot-duration-minutes-field')),
          )
          .controller
          ?.text,
      '999',
    );
    await tester.enterText(
      find.byKey(const Key('slot-duration-seconds-field')),
      '0',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.single.count, 999 * 60);

    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Target 999:00'), findsOneWidget);
  });

  testWidgets('a finished routine stays on its tab, greyed, with a check', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    final name = madeRoutines(model).single.name;
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('$name done'), findsOneWidget);

    await tester.tap(find.text('Back to list'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('home-tab-main')), findsOneWidget);
    expect(find.text('Waiting'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('home-list')),
        matching: find.text(name),
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('Move to waiting'), findsNothing);
    expect(find.text('Waiting'), findsNothing);
    expect(
      find.byKey(Key('routine-check-${madeRoutines(model).single.id}')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Icon>(
            find.byKey(Key('routine-check-${madeRoutines(model).single.id}')),
          )
          .size,
      32,
    );
    expect(madeRoutines(model).single.playedAt, isNotEmpty);
    await tester.pump(const Duration(milliseconds: 1500));

    final id = madeRoutines(model).single.id;
    final tile = tester.getRect(find.byKey(Key('routine-$id')));
    final time = tester.getRect(find.byKey(Key('routine-ready-$id')));
    final marks = tester.getRect(
      find.descendant(
        of: find.byKey(Key('routine-$id')),
        matching: find.byType(RoutineMarks),
      ),
    );
    expect(find.textContaining('Ready in'), findsOneWidget);
    expect(time.top, greaterThan(marks.bottom));
    expect(time.left, greaterThan(tile.left));
  });

  testWidgets('a waiting routine stays on its tab after it is opened', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    final name = madeRoutines(model).single.name;
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Back to list'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 4500));

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('home-list')),
        matching: find.text(name),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('$name done'), findsOneWidget);

    await tester.tap(find.text('Back to list'));
    await tester.pump();

    void expectStaysWaiting() {
      expect(find.text('Move to waiting'), findsNothing);
      expect(find.text('Waiting'), findsNothing);
      final row = find.descendant(
        of: find.byKey(const Key('home-list')),
        matching: find.text(name),
      );
      expect(row, findsOneWidget);
      expect(
        find.byKey(Key('routine-check-${madeRoutines(model).single.id}')),
        findsOneWidget,
      );
    }

    await tester.pump(const Duration(milliseconds: 400));
    expectStaysWaiting();
    await tester.pump(const Duration(milliseconds: 500));
    expectStaysWaiting();
    await tester.pump(const Duration(milliseconds: 800));
    expectStaysWaiting();
    final id = madeRoutines(model).single.id;
    expect(tester.widget<Icon>(find.byKey(Key('routine-check-$id'))).size, 32);
    await tester.pump(const Duration(milliseconds: 1200));
    expectStaysWaiting();
    expect(tester.widget<Icon>(find.byKey(Key('routine-check-$id'))).size, 32);
  });

  testWidgets('a rest duration changes in the row menu and undo puts it back', (
    tester,
  ) async {
    final model = await start(tester);
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-rest')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('30s'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-duration')), findsOneWidget);
    await tester.tap(find.byKey(const Key('slot-duration-seconds')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('45 s').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.single.restSeconds, 45);
    expect(find.byKey(const Key('slot-copy')), findsNothing);
    await tester.tap(find.text('45s'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Delete this rest?'), findsOneWidget);
    final deleteDialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(deleteDialog.actionsAlignment, MainAxisAlignment.center);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('delete-confirm')))
          .style
          ?.backgroundColor
          ?.resolve({}),
      mendingBlue,
    );
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots, isEmpty);

    await tester.tap(find.byKey(const Key('edit-multiple')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('selection-undo')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.single.restSeconds, 45);
    await tester.tap(find.byKey(const Key('selection-undo')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.single.restSeconds, 30);
  });

  testWidgets('copy on the exercise sheet inserts the copy below that row', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-copy')), findsOneWidget);
    final copyIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('slot-copy')),
        matching: find.byType(Icon),
      ),
    );
    final trashIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('slot-delete')),
        matching: find.byType(Icon),
      ),
    );
    expect(copyIcon.size, trashIcon.size);
    expect(copyIcon.size, 24);
    await tester.tap(find.byKey(const Key('slot-sets-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.first.setCount, 2);

    await tester.tap(find.text('Toe flex').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-copy')));
    await tester.pumpAndSettle();
    expect(find.text('Do you want to copy this exercise?'), findsOneWidget);
    final copyDialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(copyDialog.actionsAlignment, MainAxisAlignment.center);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('copy-confirm')))
          .style
          ?.backgroundColor
          ?.resolve({}),
      mendingBlue,
    );
    await tester.tap(find.byKey(const Key('copy-cancel')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots, hasLength(2));
    expect(find.byKey(const Key('slot-copy')), findsOneWidget);

    await tester.tap(find.byKey(const Key('slot-copy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copy-confirm')));
    await tester.pumpAndSettle();
    final slots = madeRoutines(model).single.slots;
    expect(slots, hasLength(3));
    expect(slots[0].movementId, 'toe-flex');
    expect(slots[1].movementId, 'toe-flex');
    expect(slots[2].movementId, 'ankle-stretch');
    expect(slots[1].id, isNot(slots[0].id));
    expect(slots[1].setCount, 2);
    expect(slots[1].count, slots[0].count);
    expect(find.byKey(const Key('slot-copy')), findsNothing);

    await tester.tap(find.byKey(const Key('add-routine-rest')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30s'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-copy')), findsNothing);
  });

  testWidgets('home opens a routine with play and a set count', (tester) async {
    final model = await start(tester);
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final name = madeRoutines(model).single.name;
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('home-list')),
        matching: find.text(name),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rounds:'), findsOneWidget);
    expect(find.byKey(const Key('routine-play')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('routine-sets'))).data,
      '1',
    );

    await tester.tap(find.byKey(const Key('routine-sets-add')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('routine-sets'))).data,
      '2',
    );
    expect(madeRoutines(model).single.sets, 2);
    await tester.tap(find.byKey(const Key('routine-sets-remove')));
    await tester.pump();
    expect(madeRoutines(model).single.sets, 1);
    expect(
      tester.widget<Text>(find.byKey(const Key('routine-cooldown'))).data,
      'every day',
    );
    await tester.tap(find.byKey(const Key('routine-cooldown')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-cooldown-3')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('routine-cooldown'))).data,
      'every 2 days',
    );
    expect(madeRoutines(model).single.frequencyDays, 2);
    expect(find.text('Frequency:'), findsOneWidget);
    expect(find.text('Type:'), findsOneWidget);
    expect(madeRoutines(model).single.kind, homeTabMainId);

    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    final play = tester.getSize(find.byKey(const Key('routine-play')));
    final list = tester.getSize(find.byKey(const Key('routine-edit-list')));
    expect(play.width, greaterThan(list.width * 0.8));
  });

  testWidgets('extra exercises show a count after five marks', (tester) async {
    final model = await start(tester);
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final id = madeRoutines(model).single.id;
    for (var i = 0; i < 5; i++) {
      await model.addExerciseSlot(id, 'toe-flex');
    }
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pump();
    final row = find.byKey(Key('routine-$id'));
    expect(
      find.descendant(
        of: row,
        matching: find.byKey(const Key('routine-marks-more')),
      ),
      findsNothing,
    );

    await model.addExerciseSlot(id, 'toe-flex');
    await tester.pump();
    expect(find.descendant(of: row, matching: find.text('+1')), findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.byType(BodyAreaIcon)),
      findsNWidgets(5),
    );
  });

  testWidgets('warmup and cooldown tabs hold their own routines', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    Future<void> make() async {
      await tester.tap(find.byKey(const Key('make-routine')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await make();
    final readyName = madeRoutines(model).single.name;
    await tester.pageBack();
    await tester.pumpAndSettle();

    await make();
    final waiting = model.routines.last;
    await model.recordRoutinePlay(waiting.id);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await make();
    await tester.tap(find.byKey(const Key('routine-kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Warmup').last);
    await tester.pumpAndSettle();
    final warmupName = model.routines.last.name;
    expect(model.routines.last.kind, homeTabWarmupId);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await make();
    await tester.tap(find.byKey(const Key('routine-kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cooldown').last);
    await tester.pumpAndSettle();
    final cooldownName = model.routines.last.name;
    expect(model.routines.last.kind, homeTabCooldownId);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Home'));
    await tester.pump();
    final home = find.byKey(const Key('home-list'));
    double top(String text) => tester
        .getTopLeft(find.descendant(of: home, matching: find.text(text)).first)
        .dy;
    expect(find.byKey(const Key('home-tab-main')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-warmup')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-cooldown')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-add')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-edit')), findsOneWidget);
    expect(find.text('Waiting'), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(const Key('home-tab-main'))).dy,
      lessThan(top(readyName)),
    );
    expect(find.text(readyName), findsOneWidget);
    expect(find.text(waiting.name), findsOneWidget);
    expect(find.text(warmupName), findsNothing);
    expect(find.text(cooldownName), findsNothing);

    await tester.tap(find.byKey(const Key('home-tab-warmup')));
    await tester.pump();
    expect(find.text(warmupName), findsOneWidget);
    expect(find.text(readyName), findsNothing);

    await tester.tap(find.byKey(const Key('home-tab-cooldown')));
    await tester.pump();
    expect(find.text(cooldownName), findsOneWidget);
    expect(find.text(warmupName), findsNothing);
  });

  testWidgets('adding a Home tab keeps the name dialog alive until it closes', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.ensureVisible(find.byKey(const Key('home-tab-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-tab-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('home-tab-name')), 'Mobility');
    await tester.tap(find.byKey(const Key('home-tab-name-save')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Mobility'), findsOneWidget);
    expect(model.ownHomeTabs.map((tab) => tab.name), contains('Mobility'));
  });

  testWidgets('a long press reorders main routines', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    Future<void> make() async {
      await tester.tap(find.byKey(const Key('make-routine')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await make();
    await make();
    final before = model.routines.map((routine) => routine.id).toList();
    await tester.tap(find.text('Home'));
    await tester.pump();

    await _holdDrag(
      tester,
      find.byKey(Key('routine-${before.first}')),
      find.byKey(const Key('home-end-main')),
    );

    expect(model.routines.map((routine) => routine.id), [
      ...before.skip(1),
      before.first,
    ]);
    expect(
      model.routines.every((routine) => routine.kind == homeTabMainId),
      isTrue,
    );
    final home = find.byKey(const Key('home-list'));
    double top(String text) => tester
        .getTopLeft(find.descendant(of: home, matching: find.text(text)).first)
        .dy;
    expect(
      top(model.routines[before.length - 2].name),
      lessThan(top(model.routines.last.name)),
    );
  });

  testWidgets('dragging a routine onto the cooldown tab changes its tab', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final name = madeRoutines(model).single.name;
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(
        find.byKey(Key('routine-${madeRoutines(model).single.id}')),
      ),
    );
    await tester.pump(kLongPressTimeout);
    await tester.pump();
    expect(find.byKey(const Key('home-tab-cooldown')), findsOneWidget);
    await gesture.moveTo(
      tester.getCenter(find.byKey(const Key('home-tab-cooldown'))),
    );
    await tester.pump();
    await gesture.moveTo(
      tester.getCenter(find.byKey(const Key('home-tab-cooldown'))),
    );
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(madeRoutines(model).single.kind, homeTabCooldownId);
    expect(find.text(name), findsOneWidget);
    expect(find.text('Hip circuit'), findsNothing);
  });

  Future<void> addNamed(AppModel model, List<String> names) async {
    for (final name in names) {
      final routine = await model.createRoutine();
      await model.renameRoutine(routine.id, name);
    }
  }

  void expectMoreOnFold(WidgetTester tester, String routineId) {
    final list = tester.getRect(find.byKey(const Key('home-list')));
    final row = tester.getRect(find.byKey(Key('routine-$routineId')));
    final band = tester.getRect(find.byKey(const Key('home-tab-peek')));
    final more = tester.getCenter(find.byKey(const Key('home-tab-more')));
    expect(band.width, closeTo(row.width - 32, 1));
    expect((more.dx - band.center.dx).abs(), lessThan(2));
    expect((more.dy - band.bottom).abs(), lessThan(2));
    expect((more.dx - list.center.dx).abs(), lessThan(24));
  }

  void expectLessOnBand(WidgetTester tester) {
    final list = tester.getRect(find.byKey(const Key('home-list')));
    final band = tester.getRect(find.byKey(const Key('home-tab-peek')));
    final more = tester.getRect(find.byKey(const Key('home-tab-more')));
    final less = tester.getRect(find.byKey(const Key('home-tab-less')));
    expect(less.overlaps(band), isTrue);
    expect(less.left, lessThan(more.left));
    expect(less.right, lessThanOrEqualTo(more.left + 1));
    expect(less.left, lessThan(list.center.dx));
  }

  void expectBatchBreak(WidgetTester tester, String routineId, Key key) {
    final row = tester.getRect(find.byKey(Key('routine-$routineId')));
    final mark = tester.getRect(find.byKey(key));
    expect(mark.width, closeTo(row.width * 0.25, 2));
    expect(mark.height, closeTo(row.height * 0.2, 4));
    expect((mark.center.dx - row.center.dx).abs(), lessThan(2));
  }

  testWidgets('main shows five routines and see more reveals the next five', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 2200));
    await addNamed(model, [for (var i = 1; i <= 6; i++) 'Main $i']);
    await tester.pump();

    expect(find.text('Main 4'), findsOneWidget);
    expect(find.text('Main 5'), findsNothing);
    expect(find.byKey(const Key('home-tab-less')), findsNothing);
    expect(find.byKey(const Key('home-tab-peek')), findsOneWidget);
    expectMoreOnFold(tester, model.routines.first.id);

    await tester.tap(find.byKey(const Key('home-tab-more')));
    await tester.pump();
    expect(find.text('Main 6'), findsOneWidget);
    expect(find.byKey(const Key('home-tab-peek')), findsNothing);
    expect(find.byKey(const Key('home-tab-more')), findsNothing);
    expect(find.text('See less'), findsOneWidget);
    expectBatchBreak(
      tester,
      model.routines[4].id,
      const Key('home-tab-break-5'),
    );

    await tester.tap(find.byKey(const Key('home-tab-less')));
    await tester.pump();
    expect(find.text('Main 6'), findsNothing);
    expect(find.byKey(const Key('home-tab-break-5')), findsNothing);
    expect(find.byKey(const Key('home-tab-peek')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-more')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-less')), findsNothing);
  });

  testWidgets('each see more reveals the next five main routines', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 2800));
    await addNamed(model, [for (var i = 1; i <= 11; i++) 'Main $i']);
    await tester.pump();
    expect(find.text('Main 4'), findsOneWidget);
    expect(find.text('Main 5'), findsNothing);
    expect(find.text('Main 11'), findsNothing);
    expect(find.byKey(const Key('home-tab-peek')), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-tab-more')));
    await tester.pump();
    expect(find.text('Main 9'), findsOneWidget);
    expect(find.text('Main 10'), findsNothing);
    expect(find.byKey(const Key('home-tab-peek')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-more')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-less')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-break-10')), findsNothing);
    expectMoreOnFold(tester, model.routines.first.id);
    expectLessOnBand(tester);
    expectBatchBreak(
      tester,
      model.routines[4].id,
      const Key('home-tab-break-5'),
    );

    await tester.tap(find.byKey(const Key('home-tab-more')));
    await tester.pump();
    expect(find.text('Main 11'), findsOneWidget);
    expect(find.byKey(const Key('home-tab-peek')), findsNothing);
    expect(find.byKey(const Key('home-tab-more')), findsNothing);
    expect(find.byKey(const Key('home-tab-less')), findsOneWidget);
    expectBatchBreak(
      tester,
      model.routines[9].id,
      const Key('home-tab-break-10'),
    );

    await tester.tap(find.byKey(const Key('home-tab-less')));
    await tester.pump();
    expect(find.text('Main 11'), findsNothing);
    expect(find.byKey(const Key('home-tab-break-10')), findsNothing);
    expect(find.byKey(const Key('home-tab-break-5')), findsOneWidget);
  });

  testWidgets('see less acts on release and both labels follow the text size', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 2800));
    await addNamed(model, [for (var i = 1; i <= 11; i++) 'Main $i']);
    await tester.pump();
    await tester.tap(find.byKey(const Key('home-tab-more')));
    await tester.pump();

    final more = tester.getSize(find.text('See more')).height;
    final less = tester.getSize(find.text('See less')).height;
    await model.setTextSize(textSizeScales.length - 1);
    await tester.pump();
    expect(tester.getSize(find.text('See more')).height, greaterThan(more));
    expect(tester.getSize(find.text('See less')).height, greaterThan(less));
    expectLessOnBand(tester);

    final point = tester.getCenter(find.byKey(const Key('home-tab-less')));
    final gesture = await tester.startGesture(point);
    await gesture.moveTo(const Offset(4, 4));
    await gesture.up();
    await tester.pump();
    expect(find.text('Main 6'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-tab-less')));
    await tester.pump();
    expect(find.text('Main 6'), findsNothing);
  });

  testWidgets('search hides routines that do not match on the open tab', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 2200));
    await addNamed(model, [
      'Cedar main',
      'Other main',
      'Quiet set',
      'Cedar wait',
      'Other wait',
      'Cedar warm',
      'Other warm',
      'Cedar cool',
      'Other cool',
    ]);
    final quiet = model.routines.firstWhere(
      (routine) => routine.name == 'Quiet set',
    );
    await model.addExerciseSlot(quiet.id, 'ankle-stretch');
    for (final name in ['Cedar wait', 'Other wait']) {
      final routine = model.routines.firstWhere((item) => item.name == name);
      await model.recordRoutinePlay(routine.id);
    }
    for (final entry in {
      'Cedar warm': homeTabWarmupId,
      'Other warm': homeTabWarmupId,
      'Cedar cool': homeTabCooldownId,
      'Other cool': homeTabCooldownId,
    }.entries) {
      final routine = model.routines.firstWhere(
        (item) => item.name == entry.key,
      );
      await model.setRoutineKind(routine.id, entry.value);
    }
    await tester.pump();

    await tester.tap(find.byKey(const Key('home-search')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('home-routine-search')),
      'cedar',
    );
    await tester.pump();

    expect(find.text('Cedar main'), findsOneWidget);
    expect(find.text('Cedar wait'), findsOneWidget);
    expect(find.text('Cedar warm'), findsNothing);
    expect(find.text('Cedar cool'), findsNothing);
    expect(find.text('Other main'), findsNothing);
    expect(find.text('Other wait'), findsNothing);
    expect(find.text('Quiet set'), findsNothing);
    expect(find.text('Waiting'), findsNothing);
    expect(find.byKey(const Key('home-tab-warmup')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-cooldown')), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-tab-warmup')));
    await tester.pump();
    expect(find.text('Cedar warm'), findsOneWidget);
    expect(find.text('Other warm'), findsNothing);
    expect(find.text('Cedar main'), findsNothing);

    await tester.tap(find.byKey(const Key('home-tab-main')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('home-routine-search')),
      'ankle',
    );
    await tester.pump();
    expect(find.text('Quiet set'), findsOneWidget);
    expect(find.text('Cedar main'), findsNothing);
    expect(find.text('Waiting'), findsNothing);

    await tester.enterText(find.byKey(const Key('home-routine-search')), '');
    await tester.pump();
    if (find.byKey(const Key('home-tab-more')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('home-tab-more')));
      await tester.pump();
    }
    expect(find.text('Other main'), findsOneWidget);
    expect(find.text('Other wait'), findsOneWidget);
    expect(find.text('Quiet set'), findsOneWidget);
    expect(find.text('Waiting'), findsNothing);
    expect(find.byKey(const Key('home-tab-warmup')), findsOneWidget);
    expect(find.byKey(const Key('home-tab-cooldown')), findsOneWidget);
  });

  testWidgets('the add row stays while rounds scroll away', (tester) async {
    await start(tester, size: const Size(390, 700));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byKey(const Key('add-routine-rest')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('routine-edit-list')).first,
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    expect(find.text('Rounds:'), findsNothing);
    expect(find.text('Frequency:'), findsNothing);
    expect(find.text('Type:'), findsNothing);
    final addTop = tester
        .getRect(find.byKey(const Key('add-routine-slot')))
        .top;
    expect(addTop, greaterThanOrEqualTo(0));
    expect(addTop, lessThan(700));
  });

  testWidgets('selected rows delete together and can move up', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('add-routine-rest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    await tester.tap(find.byKey(const Key('edit-multiple')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-select-1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('selection-up')));
    await tester.pumpAndSettle();
    expect(
      [for (final slot in madeRoutines(model).single.slots) slot.movementId],
      [null, 'toe-flex', 'ankle-stretch'],
    );
    await tester.tap(find.byKey(const Key('selection-undo')));
    await tester.pumpAndSettle();
    expect(
      [for (final slot in madeRoutines(model).single.slots) slot.movementId],
      ['toe-flex', null, 'ankle-stretch'],
    );
    await tester.tap(find.byKey(const Key('selection-redo')));
    await tester.pumpAndSettle();
    expect(
      [for (final slot in madeRoutines(model).single.slots) slot.movementId],
      [null, 'toe-flex', 'ankle-stretch'],
    );

    await tester.tap(find.byKey(const Key('selection-copy')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots, hasLength(4));
    expect(madeRoutines(model).single.slots.last.isRest, isTrue);
    await tester.tap(find.byKey(const Key('selection-undo')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots, hasLength(3));

    await tester.tap(find.byKey(const Key('slot-select-1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('selection-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Delete the selected rows?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('delete-cancel')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots, hasLength(3));
    await tester.tap(find.byKey(const Key('selection-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots, hasLength(1));
    expect(madeRoutines(model).single.slots.single.movementId, 'ankle-stretch');
  });

  testWidgets('skipping a review writes nothing', (tester) async {
    final store = MemoryMendingStore(
      StoreData(
        initialized: true,
        exercises: seedExercises(testCatalog),
        completions: [
          Completion(
            user: melissaProfileId,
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
            user: melissaProfileId,
            movementId: 'toe-flex',
            completedAt: completedAt,
            sets: 1,
            reps: 10,
          ),
          Completion(
            user: melissaProfileId,
            movementId: 'arch-roll',
            completedAt: DateTime(2026, 11, 24, 9, 30),
            sets: 1,
            reps: 10,
          ),
        ],
        reviews: const [],
        skippedReviewSession: null,
      ),
      now: () => DateTime(2026, 11, 25, 8),
    );
    expect(find.text('Feet'), findsOneWidget);
    expect(find.text('Nov 24'), findsOneWidget);
    expect(find.text('throbbing'), findsNothing);
    expect(find.text('Hurt'), findsNothing);
    _expectFeelingLines(tester);
    expect(find.text('Toe flex'), findsNothing);
    expect(find.text('Arch roll'), findsNothing);
    expect(find.byType(BodyAreaIcon), findsOneWidget);

    await tester.tap(find.text('Fine'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final review = model.reviews.single;
    expect(review.movementId, 'arch-roll');
    expect(review.area, BodyArea.feet);
    expect(review.sensation, Sensation.fine);
    expect(
      review.exercisedAt.isAtSameMomentAs(DateTime(2026, 11, 24, 9, 30)),
      isTrue,
    );
    expect(model.completions, hasLength(2));
  });

  testWidgets('a routine slot starts with no side and plays one page', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-rest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('movement-search')), 'Step up');
    await tester.pump();
    await tester.tap(find.byKey(const Key('pick-step-up')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    expect(madeRoutines(model).single.slots.last.side, isNull);
    expect(find.text('Both'), findsNothing);
    expect(find.text('45 s'), findsOneWidget);

    await tester.tap(find.text('Step up'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-side-both')), findsOneWidget);
    expect(find.byKey(const Key('slot-side-left')), findsOneWidget);
    expect(find.byKey(const Key('slot-side-right')), findsOneWidget);
    await tester.tap(find.byKey(const Key('slot-side-left')));
    await tester.pump();
    expect(madeRoutines(model).single.slots.last.side, isNull);
    await tester.tap(find.byKey(const Key('slot-side-left')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-side-left')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.last.side, SlotSide.left);
    expect(find.text('L'), findsOneWidget);
    final side = tester.widget<Text>(find.text('L'));
    expect(side.style?.color, paletteWhite);
    expect(side.style?.fontSize, 16);
    final badge = find.byKey(const Key('side-badge-L'));
    expect(tester.widget<ColoredBox>(badge).color, palettePickRing);
    final box = tester.getSize(badge);
    expect(box.width, box.height);

    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Rest'), findsNWidgets(2));
    expect(find.text('Next: Step up, left side'), findsNothing);

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Left side'), findsOneWidget);
    expect(find.text('Right side'), findsNothing);
    expect(find.text('Target 0:45'), findsOneWidget);
    expect(find.text('Rest'), findsNothing);
    _expectSideCorner(tester, 'Left side');

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Right side'), findsNothing);
    expect(find.text('Left side'), findsNothing);
    expect(model.completions.single.side, SlotSide.left);
  });

  testWidgets('every routine slot can set a side', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    expect(madeRoutines(model).single.slots.last.side, isNull);
    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-side-both')), findsOneWidget);
    expect(find.byKey(const Key('slot-side-left')), findsOneWidget);
    expect(find.byKey(const Key('slot-side-right')), findsOneWidget);
    await tester.tap(find.byKey(const Key('slot-side-both')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.last.side, SlotSide.both);
    expect(find.byKey(const Key('side-badge-Both')), findsNothing);
    expect(find.byKey(const Key('side-badge-L')), findsNothing);
    expect(find.byKey(const Key('side-badge-R')), findsNothing);

    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-side-left')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-side-left')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.last.side, isNull);
    expect(find.byKey(const Key('side-badge-L')), findsNothing);

    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-side-right')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.slots.last.side, SlotSide.right);
  });

  testWidgets('play stays centered while choosing a subset', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('add-routine-rest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('routine-sets-add')));
    await tester.pump();

    final play = tester.getRect(find.byKey(const Key('routine-play')));
    final label = tester.getRect(find.text('Play'));
    expect((label.center.dx - play.center.dx).abs(), lessThan(8));
    expect(find.byKey(const Key('routine-play-options')), findsNothing);

    await tester.tap(find.byKey(const Key('routine-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Play subset'), findsOneWidget);
    await tester.tap(find.byKey(const Key('routine-play-subset')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('routine-sets')), findsNothing);
    expect(find.byKey(const Key('add-routine-slot')), findsNothing);
    expect(find.text('Play subset'), findsWidgets);
    for (var index = 0; index < 3; index++) {
      final decoration =
          tester
                  .widget<AnimatedContainer>(
                    find.byKey(Key('routine-slot-$index')),
                  )
                  .decoration!
              as BoxDecoration;
      final border = decoration.border! as Border;
      expect(border.top.color, palettePickRing);
    }

    expect(madeRoutines(model).single.sets, 2);
    expect(find.text('Exit subset play'), findsOneWidget);
    expect(find.byKey(const Key('selection-undo')), findsNothing);
    await tester.tap(find.byKey(const Key('exit-subset-play')));
    await tester.pump();
    expect(find.text('Exit subset play'), findsNothing);
    expect(find.byKey(const Key('selection-undo')), findsNothing);
    expect(find.byKey(const Key('edit-multiple')), findsOneWidget);
    await tester.tap(find.byKey(const Key('routine-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-play-subset')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    expect(find.byType(SessionPage), findsNothing);

    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    expect(find.byIcon(Icons.check_box), findsOneWidget);
    final checked =
        tester
                .widget<AnimatedContainer>(
                  find.byKey(const Key('routine-slot-0')),
                )
                .decoration!
            as BoxDecoration;
    expect(checked.color, paletteBlue.withValues(alpha: paletteAlpha45));

    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.descendant(
        of: find.byType(SessionPage),
        matching: find.text('Toe flex'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(SessionPage),
        matching: find.text('Ankle stretch'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(SessionPage),
        matching: find.text('Rest'),
      ),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(SessionPage),
        matching: find.text('Toe flex'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(SessionPage),
        matching: find.text('Ankle stretch'),
      ),
      findsNothing,
    );
  });

  testWidgets('the name dialog saves before an exercise is added', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final original = madeRoutines(model).single.name;

    await tester.tap(find.byKey(const Key('routine-title')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('routine-name')),
      '  Morning feet and a much longer name  ',
    );
    await tester.tap(find.byKey(const Key('routine-name-cancel')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model).single.name, original);
    expect(find.byKey(const Key('routine-name')), findsNothing);

    await tester.tap(find.byKey(const Key('routine-title')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('routine-name')),
      '  Morning feet and a much longer name  ',
    );
    await tester.tap(find.byKey(const Key('routine-name-save')));
    await tester.pumpAndSettle();
    expect(
      madeRoutines(model).single.name,
      'Morning feet and a much longer name',
    );
    expect(find.text('Morning feet and a much longer name'), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    expect(
      madeRoutines(model).single.name,
      'Morning feet and a much longer name',
    );
    expect(find.text('Toe flex'), findsWidgets);
  });

  testWidgets('a checked row stays selected for subset play', (tester) async {
    await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    await tester.tap(find.byKey(const Key('edit-multiple')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-select-0')));
    await tester.pump();
    expect(find.byIcon(Icons.check_box), findsOneWidget);

    await tester.tap(find.byKey(const Key('routine-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-play-subset')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('routine-sets')), findsNothing);
    expect(find.byKey(const Key('routine-cooldown')), findsNothing);
    expect(find.byIcon(Icons.check_box), findsOneWidget);

    final checked =
        tester
                .widget<AnimatedContainer>(
                  find.byKey(const Key('routine-slot-0')),
                )
                .decoration!
            as BoxDecoration;
    expect(checked.color, paletteBlue.withValues(alpha: paletteAlpha45));
    final other =
        tester
                .widget<AnimatedContainer>(
                  find.byKey(const Key('routine-slot-1')),
                )
                .decoration!
            as BoxDecoration;
    expect(other.color, isNot(checked.color));

    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.descendant(
        of: find.byType(SessionPage),
        matching: find.text('Toe flex'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(SessionPage),
        matching: find.text('Ankle stretch'),
      ),
      findsNothing,
    );
  });

  testWidgets('a logged exercise keeps a stopwatch until it is ready', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(
      tester,
      now: () => clock,
      size: const Size(390, 1400),
      initial: StoreData(
        initialized: true,
        exercises: seedExercises(testCatalog),
        completions: [
          Completion(
            user: melissaProfileId,
            movementId: 'ankle-stretch',
            completedAt: clock,
            sets: 1,
            reps: 30,
          ),
        ],
        reviews: const [],
        skippedReviewSession: null,
        routines: [
          Routine(
            id: 'r1',
            name: 'Morning',
            slots: [
              RoutineSlot.exercise(id: 's1', movementId: 'ankle-stretch'),
              RoutineSlot.rest(id: 's2'),
            ],
          ),
          Routine(
            id: 'r2',
            name: 'Evening',
            slots: [
              RoutineSlot.exercise(id: 's3', movementId: 'ankle-stretch'),
            ],
          ),
        ],
      ),
    );

    await tester.tap(find.byKey(const Key('routine-r1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-done-0')), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-r2')));
    await tester.pumpAndSettle();
    expect(find.text('⏱️'), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    clock = clock.add(const Duration(hours: 19));
    await tester.tap(find.byKey(const Key('routine-r2')));
    await tester.pumpAndSettle();
    expect(find.text('⏱️'), findsNothing);
    expect(find.byIcon(Icons.drag_indicator), findsOneWidget);
  });

  testWidgets('the time editor closes when a tab is tapped', (tester) async {
    await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-duration')), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-duration')), findsNothing);
    expect(find.byKey(const Key('make-routine')), findsOneWidget);

    await tester.tap(find.byType(RoutineRow).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-duration')), findsOneWidget);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-duration')), findsNothing);
    expect(find.byKey(const Key('routine-title')), findsNothing);
    expect(find.byKey(const Key('history-mode')), findsOneWidget);
  });

  testWidgets('the pencil returns to the routine until a tab resets it', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 430));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('add-routine-rest')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Rest'),
      120,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('routine-edit-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rest'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-duration')), findsOneWidget);
    expect(find.byKey(const Key('slot-info')), findsNothing);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    double listOffset() {
      return tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const Key('routine-edit-list')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .pixels;
    }

    await tester.drag(
      find.byKey(const Key('routine-edit-list')),
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();
    final addBottom = tester
        .getRect(find.byKey(const Key('add-routine-slot')))
        .bottom;
    final row = tester.getRect(find.byKey(const Key('routine-slot-0')));
    if (row.center.dy < addBottom + 8) {
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const Key('routine-edit-list')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      position.jumpTo(
        (position.pixels - (addBottom + 12 - row.center.dy)).clamp(
          0,
          position.maxScrollExtent,
        ),
      );
      await tester.pump();
    }
    final place = listOffset();
    expect(place, greaterThan(0));

    await tester.tap(find.byKey(const Key('routine-slot-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slot-info')), findsOneWidget);
    await tester.tap(find.byKey(const Key('slot-info')));
    await tester.pumpAndSettle();
    expect(find.byType(MovementPage), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('exercise-title')),
      300,
      scrollable: find.descendant(
        of: find.byType(MovementPage),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('exercise-title'))).data,
      'Toe flex',
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('routine-title')), findsOneWidget);
    expect(find.byKey(const Key('slot-duration')), findsOneWidget);
    expect(find.byKey(const Key('exercise-title')), findsNothing);
    expect(listOffset(), closeTo(place, 1));

    await tester.tap(find.byKey(const Key('slot-info')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('make-routine')), findsOneWidget);
    expect(find.byKey(const Key('routine-title')), findsNothing);
    expect(find.byKey(const Key('exercise-title')), findsNothing);
  });

  testWidgets('the routine menu copies and deletes', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final name = madeRoutines(model).single.name;
    await tester.tap(find.byKey(const Key('routine-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy routine'));
    await tester.pumpAndSettle();
    expect(madeRoutines(model), hasLength(2));
    expect(model.routines.last.name, '$name 2');
    expect(find.text('Copied as $name 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('routine-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete routine'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this routine?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(madeRoutines(model), hasLength(1));
    expect(madeRoutines(model).single.name, '$name 2');
    expect(find.byKey(const Key('make-routine')), findsOneWidget);
  });

  testWidgets('pause freezes the exercise clock and the rest clock', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await startExercise(tester, 'Ankle stretch', rest: true, celebrate: false);
    expect(find.text('0:00'), findsOneWidget);

    clock = clock.add(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('0:05'), findsOneWidget);
    await tester.tap(find.byKey(const Key('session-pause')));
    await tester.pump();
    clock = clock.add(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('0:05'), findsOneWidget);
    expect(find.byTooltip('Play'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-pause')));
    await tester.pump();
    clock = clock.add(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('0:09'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('0:00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('session-pause')));
    await tester.pump();
    clock = clock.add(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text('0:00'), findsOneWidget);
    expect(find.byKey(const Key('rest-elapsed')), findsOneWidget);
  });

  testWidgets('a shorter hold flashes once the elapsed time has passed it', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await startExercise(tester, 'Ankle stretch');
    clock = clock.add(const Duration(seconds: 12));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('session-reps-remove')));
      await tester.pump();
    }
    expect(find.text('Target 0:15'), findsOneWidget);
    expect(find.byKey(const Key('set-ready')), findsNothing);
    await tester.tap(find.byKey(const Key('session-reps-remove')));
    await tester.pump();
    expect(find.text('Target 0:10'), findsOneWidget);
    expect(find.byKey(const Key('set-ready')), findsOneWidget);
  });

  testWidgets('a changed hold is kept for the next round and the routine', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('routine-sets-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-reps-remove')));
    await tester.pump();
    expect(find.text('Target 0:25'), findsOneWidget);
    expect(madeRoutines(model).single.slots.single.count, 25);
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Target 0:25'), findsOneWidget);
  });

  testWidgets('play keeps the timer in the same place on rest and later sets', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 1400));
    await startExercise(tester, 'Ankle stretch', rest: true, celebrate: false);
    final oneSet = tester.getTopLeft(find.byKey(const Key('set-elapsed'))).dy;
    expect(find.byKey(const Key('session-set-line')), findsOneWidget);
    expect(find.text('Set 1 of 1'), findsNothing);

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Rest'), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byKey(const Key('session-rest-mark')),
        matching: find.text('Rest'),
      ),
      findsOneWidget,
    );
    expect(find.text('zzz'), findsNothing);
    expect(find.byKey(const Key('session-rest-mark')), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const Key('rest-elapsed'))).dy, oneSet);
    final restMark = tester.getRect(find.byKey(const Key('session-rest-mark')));
    expect(restMark.width, greaterThan(restMark.height * 1.2));
  });

  testWidgets('a two-set play keeps the timer with the one-set place', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.text('Ankle stretch'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot-sets-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Set 1 of 2'), findsOneWidget);
    final twoSet = tester.getTopLeft(find.byKey(const Key('set-elapsed'))).dy;

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Rest'), findsNWidgets(2));
    expect(tester.getTopLeft(find.byKey(const Key('rest-elapsed'))).dy, twoSet);

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Set 2 of 2'), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const Key('set-elapsed'))).dy, twoSet);
  });

  testWidgets('a long session name stays one line until it is tapped', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    const name = 'Arch roll held along the whole foot until the line wraps';
    await model.addExercise(
      MovementType(
        id: 'long-roll',
        name: name,
        area: BodyArea.feet,
        defaultSets: 1,
        defaultReps: 10,
        defaultFrequency: 1,
        description: 'A long name.',
      ),
    );
    await tester.pump();
    await startExercise(tester, name, rest: true, celebrate: false);
    final title = tester.widget<Text>(find.byKey(const Key('session-title')));
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);
    final closed = tester.getTopLeft(find.byKey(const Key('set-elapsed'))).dy;
    final closedHeight = tester
        .getSize(find.byKey(const Key('session-title')))
        .height;

    await tester.tap(find.byKey(const Key('session-title')));
    await tester.pump();
    final open = tester.widget<Text>(find.byKey(const Key('session-title')));
    expect(open.maxLines, isNull);
    expect(
      tester.getSize(find.byKey(const Key('session-title'))).height,
      greaterThan(closedHeight),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('set-elapsed'))).dy,
      greaterThan(closed),
    );

    await tester.tap(find.byKey(const Key('session-title')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('session-title'))).maxLines,
      1,
    );
    expect(tester.getTopLeft(find.byKey(const Key('set-elapsed'))).dy, closed);

    await tester.tap(find.byKey(const Key('session-title')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Rest'), findsNWidgets(2));
    await tester.tap(find.byKey(const Key('session-previous')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('session-title'))).maxLines,
      1,
    );
    expect(tester.getTopLeft(find.byKey(const Key('set-elapsed'))).dy, closed);
  });

  testWidgets('opening a long session name keeps sizes and scrolls the body', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(320, 568));
    const name = 'Arch roll held along the whole foot until the line wraps';
    await model.addExercise(
      MovementType(
        id: 'long-roll',
        name: name,
        area: BodyArea.feet,
        defaultSets: 1,
        defaultReps: 10,
        defaultFrequency: 1,
        description: 'A long name.',
      ),
    );
    await tester.pump();
    await startExercise(tester, name, celebrate: false);

    Finder verticalBodyScroll() => find.descendant(
      of: find.byType(SessionPage),
      matching: find.byWidgetPredicate((widget) {
        return widget is Scrollable &&
            (widget.axisDirection == AxisDirection.down ||
                widget.axisDirection == AxisDirection.up);
      }),
    );

    expect(verticalBodyScroll(), findsNothing);
    final ring = tester.getSize(find.byType(CircularProgressIndicator));
    final minus = tester.getSize(find.byKey(const Key('session-reps-remove')));
    final plus = tester.getSize(find.byKey(const Key('session-reps-add')));
    final clip = tester.getSize(find.byType(MovementVisualView));
    final next = tester.getRect(find.byKey(const Key('session-next')));

    await tester.tap(find.byKey(const Key('session-title')));
    await tester.pump();

    final openRing = tester.getSize(find.byType(CircularProgressIndicator));
    expect(openRing.width, closeTo(ring.width, 0.5));
    expect(openRing.height, closeTo(ring.height, 0.5));
    final openMinus = tester.getSize(
      find.byKey(const Key('session-reps-remove')),
    );
    expect(openMinus.width, closeTo(minus.width, 0.5));
    expect(openMinus.height, closeTo(minus.height, 0.5));
    final openPlus = tester.getSize(find.byKey(const Key('session-reps-add')));
    expect(openPlus.width, closeTo(plus.width, 0.5));
    expect(openPlus.height, closeTo(plus.height, 0.5));
    final openClip = tester.getSize(find.byType(MovementVisualView));
    expect(openClip.width, closeTo(clip.width, 0.5));
    expect(openClip.height, closeTo(clip.height, 0.5));
    expect(tester.getRect(find.byKey(const Key('session-next'))), next);
    expect(verticalBodyScroll(), findsOneWidget);
    final scroll = tester.state<ScrollableState>(verticalBodyScroll());
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    await tester.drag(verticalBodyScroll(), const Offset(0, -80));
    await tester.pump();
    expect(scroll.position.pixels, greaterThan(0));
    expect(tester.getRect(find.byKey(const Key('session-next'))), next);
  });

  testWidgets('the exercise screen fits on a small phone', (tester) async {
    await start(tester, size: const Size(320, 568));
    await startExercise(tester, 'Ankle stretch');
    final visual = tester.getRect(find.byType(MovementVisualView));
    final next = tester.getRect(find.byKey(const Key('session-next')));
    expect(visual.bottom, lessThanOrEqualTo(next.top));
    expect(
      visual.top,
      greaterThan(tester.getRect(find.text('Target 0:30')).bottom),
    );
    expect(visual.width, greaterThan(visual.height * 1.2));
    expect(
      visual.top - tester.getRect(find.text('Target 0:30')).bottom,
      greaterThan(12),
    );
    expect(tester.takeException(), isNull);
    final skip = tester.getSize(find.byKey(const Key('session-skip')));
    expect(skip.height, next.height);
    final skipButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('session-skip')),
    );
    expect(skipButton.style?.shape?.resolve({}), isA<RoundedRectangleBorder>());
    final ring = tester.getRect(find.byType(CircularProgressIndicator));
    final pause = tester.getRect(find.byKey(const Key('session-pause')));
    expect(pause.width, greaterThanOrEqualTo(ring.width - 10));
    final clock = tester.getRect(find.byKey(const Key('set-elapsed')));
    expect((clock.center.dy - ring.center.dy).abs(), lessThan(2));
    final mark = tester.getRect(find.byKey(const Key('session-pause-mark')));
    final above = mark.top - clock.bottom;
    final below = ring.bottom - 5 - mark.bottom;
    expect((above - below).abs(), lessThan(2));
    expect(mark.top, greaterThan(clock.bottom));
  });

  testWidgets('tapping the visual opens it over the screen', (tester) async {
    await start(tester, size: const Size(390, 844));
    await startExercise(tester, 'Ankle stretch');
    final before = tester.getSize(find.byType(MovementVisualView));
    await tester.tap(find.byType(MovementVisualView));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('session-visual-cover')), findsOneWidget);
    final after = tester.getSize(find.byType(MovementVisualView));
    expect(after.width, greaterThan(before.width));
    expect(after.height, greaterThan(before.height));
    await tester.tap(find.byKey(const Key('session-visual-cover')));
    await tester.pump();
    expect(find.byKey(const Key('session-visual-cover')), findsNothing);
  });

  testWidgets('skip shows an X and then the exercise after the rest', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 1400));
    await startExercise(
      tester,
      'Ankle stretch',
      rest: true,
      again: true,
      celebrate: false,
    );
    await tester.tap(find.byKey(const Key('session-skip')));
    await tester.pump();
    expect(find.byKey(const Key('skip-mark')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Rest'), findsNothing);
    expect(find.byKey(const Key('skip-mark')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('skip-mark')), findsNothing);
  });

  testWidgets('a long exercise name wraps, then keeps the first line', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 480));
    const name = 'Arch roll held along the whole foot until the line wraps';
    await model.addExercise(
      MovementType(
        id: 'long-roll',
        name: name,
        area: BodyArea.feet,
        defaultSets: 1,
        defaultReps: 10,
        defaultFrequency: 1,
        description: 'A long name.',
      ),
    );
    await tester.pump();
    await openMovement(tester, name);
    final before = tester
        .getSize(find.byKey(const Key('collapsing-title')))
        .height;
    expect(
      tester.widget<Text>(find.byKey(const Key('exercise-title'))).data,
      name,
    );
    final scroll = find
        .descendant(
          of: find.byType(MovementPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.drag(scroll, const Offset(0, -400));
    await tester.pumpAndSettle();
    final after = tester
        .getSize(find.byKey(const Key('collapsing-title')))
        .height;
    expect(before, greaterThan(after + 8));
    expect(
      tester.widget<Text>(find.byKey(const Key('exercise-title'))).data,
      name,
    );
  });

  testWidgets('a hidden exercise is grey at the bottom of search', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 900));
    await model.setHidden(model.catalog.byId('arch-roll'), true);
    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('movement-search')), 'arch');
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Arch dome')).dy,
      lessThan(tester.getTopLeft(find.text('Arch roll')).dy),
    );
    final tile = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Arch roll'),
    );
    expect(
      tile.tileColor,
      movementMarkColor(
        tester.element(find.text('Arch roll')),
        passed: false,
        hidden: true,
      ),
    );
  });

  testWidgets('changing body part moves the exercise to that filter', (
    tester,
  ) async {
    final model = await start(tester);
    await openMovement(tester, 'Arch roll');
    await tester.tap(find.byKey(const Key('exercise-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('change-body-part')));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Shoulders').first);
    await tester.pump();
    await tester.tap(find.byKey(const Key('body-part-apply')));
    await tester.pumpAndSettle();
    expect(model.findExercise('arch-roll')!.areaOverride, BodyArea.shoulders);
    expect(find.text('Shoulders'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openBodyFold(tester);
    await tester.tap(find.bySemanticsLabel('Feet').first);
    await tester.pump();
    await tester.tap(find.byKey(const Key('body-fold-apply')));
    await tester.pumpAndSettle();
    expect(find.text('Arch roll'), findsNothing);

    await openBodyFold(tester);
    await tester.tap(find.bySemanticsLabel('Feet').first);
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Shoulders').first);
    await tester.pump();
    await tester.tap(find.byKey(const Key('body-fold-apply')));
    await tester.pumpAndSettle();
    expect(find.text('Arch roll'), findsOneWidget);
  });

  testWidgets('a routine can add a new exercise', (tester) async {
    await start(tester);
    await openPicker(tester);
    expect(find.byKey(const Key('add-custom-exercise')), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-custom-exercise')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('add-exercise-name')),
      'Hip hinge',
    );
    await tester.enterText(
      find.byKey(const Key('add-exercise-description')),
      'Hinge at the hips.',
    );
    await tester.tap(find.byKey(const Key('save-exercise')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Hip hinge'),
      400,
      scrollable: find.descendant(
        of: find.byKey(const Key('exercise-list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      tester.widget<Checkbox>(find.byKey(const Key('pick-hip-hinge'))).value,
      isTrue,
    );
  });

  testWidgets('a slot types weight, and play logs that load', (tester) async {
    final model = await start(tester, size: const Size(390, 1600));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();

    expect(find.text('Weight'), findsOneWidget);
    expect(find.byKey(const Key('slot-weight-assisted')), findsNothing);
    expect(find.byKey(const Key('slot-duration-remove')), findsNothing);
    final weightPill = find.byKey(const Key('slot-weight-pill'));
    final closedWeight = tester.getSize(weightPill);
    await tester.tap(find.byKey(const Key('slot-weight-edit')));
    await tester.pump();
    expect(tester.getSize(weightPill), closedWeight);
    expect(
      find.descendant(of: weightPill, matching: find.text('lb')),
      findsOneWidget,
    );
    final typedWeight = tester.widget<DecoratedBox>(
      find.descendant(of: weightPill, matching: find.byType(DecoratedBox)),
    );
    final typedWeightShape = typedWeight.decoration as ShapeDecoration;
    expect((typedWeightShape.shape as StadiumBorder).side.color, mendingBlue);
    await tester.enterText(find.byKey(const Key('slot-weight-field')), '20');
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-weight-edit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();

    final saved = madeRoutines(model).single.slots.single.weight;
    expect(saved, isNotNull);
    expect(saved!, greaterThan(0));
    expect(saved * 2.2046226218, closeTo(20, 0.05));

    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(model.completions, isNotEmpty);
    expect(model.completions.last.weight, saved);
  });

  testWidgets('a slot can set repeats and shows that count on the row', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1600));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();

    expect(find.text('Sets'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('slot-sets'))).data, '1');
    expect(
      tester.getCenter(find.byKey(const Key('slot-sets-remove'))).dx,
      lessThan(tester.getCenter(find.byKey(const Key('slot-sets'))).dx),
    );
    expect(
      tester.getCenter(find.byKey(const Key('slot-sets-add'))).dx,
      greaterThan(tester.getCenter(find.byKey(const Key('slot-sets'))).dx),
    );
    final setsFill = Color.lerp(
      mendingPaper,
      Color.lerp(mendingBlue, paletteGrey, paletteMutedBlueMix)!,
      paletteSetsFillMix,
    );
    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('slot-sets-add')))
          .style
          ?.backgroundColor
          ?.resolve({}),
      setsFill,
    );
    final setsOutline = tester.widget<DecoratedBox>(
      find.ancestor(
        of: find.byKey(const Key('slot-sets')),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      ((setsOutline.decoration as ShapeDecoration).shape as StadiumBorder)
          .side
          .color,
      setsFill,
    );
    final restSpace = find.byKey(const Key('slot-set-rest-space'));
    expect(tester.widget<Visibility>(restSpace).visible, isFalse);
    final sheetHeight = tester.getSize(restSpace).height;
    final applyTop = tester.getTopLeft(find.byKey(const Key('slot-apply'))).dy;

    await tester.tap(find.byKey(const Key('slot-sets-add')));
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('slot-sets'))).data, '2');
    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('slot-sets-remove')))
          .style
          ?.backgroundColor
          ?.resolve({}),
      setsFill,
    );
    expect(tester.widget<Visibility>(restSpace).visible, isTrue);
    expect(find.text('Rest'), findsOneWidget);
    expect(find.byKey(const Key('slot-set-rest')), findsOneWidget);
    expect(tester.getSize(restSpace).height, sheetHeight);
    expect(tester.getTopLeft(find.byKey(const Key('slot-apply'))).dy, applyTop);
    expect(
      tester.getCenter(find.byKey(const Key('slot-rest-label'))).dy,
      tester.getCenter(find.byKey(const Key('slot-set-rest-minutes'))).dy,
    );
    expect(find.text('0 m'), findsWidgets);
    expect(find.text('30 s'), findsOneWidget);

    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();

    final saved = madeRoutines(model).single.slots.single;
    expect(saved.setCount, 2);
    expect(saved.restSeconds, 30);
    expect(find.byKey(const Key('slot-sets-badge-0')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('slot-sets-badge-0'))).data,
      '2',
    );
    final badgeCircle = tester.widget<Container>(
      find.byKey(const Key('slot-sets-circle-0')),
    );
    final badgeDecoration = badgeCircle.decoration as BoxDecoration;
    expect(badgeDecoration.color, paletteWhite);
    expect(badgeDecoration.shape, BoxShape.circle);
    expect(
      badgeDecoration.border!.top.color,
      mendingInk.withValues(alpha: paletteAlpha45),
    );
  });

  testWidgets(
    'play groups set icons and keeps the current set lit through rest',
    (tester) async {
      final model = await start(tester, size: const Size(390, 1800));
      await tester.tap(find.byKey(const Key('make-routine')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      Future<void> addExercise(String name, String id) async {
        await tester.tap(find.byKey(const Key('add-routine-slot')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('movement-search')), name);
        await tester.pump();
        await tester.tap(find.byKey(Key('pick-$id')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('add-picked')));
        await tester.pumpAndSettle();
        await placeAtBottom(tester);
      }

      Future<void> setSlotSets(String name, int sets) async {
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        for (var n = 1; n < sets; n++) {
          await tester.tap(find.byKey(const Key('slot-sets-add')));
          await tester.pump();
        }
        await tester.tap(find.byKey(const Key('slot-apply')));
        await tester.pumpAndSettle();
      }

      await addExercise('Toe flex', 'toe-flex');
      await addExercise('Ankle stretch', 'ankle-stretch');
      await tester.tap(find.byKey(const Key('add-routine-rest')));
      await tester.pumpAndSettle();
      await addExercise('Arch roll', 'arch-roll');
      await setSlotSets('Arch roll', 2);
      await addExercise('Fire hydrant', 'fire-hydrant');
      await setSlotSets('Fire hydrant', 3);

      final slots = madeRoutines(model).single.slots;
      expect(slots, hasLength(5));
      final a = slots[0].id;
      final b = slots[1].id;
      final c = slots[3].id;
      final d = slots[4].id;

      await tester.tap(find.byKey(const Key('routine-play')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      Finder setMark(String slotId, int set) =>
          find.byKey(Key('session-set-mark-$slotId-$set'));

      bool currentRing(String slotId, int set) {
        final box = tester.widget<Container>(
          find.descendant(
            of: setMark(slotId, set),
            matching: find.byType(Container),
          ),
        );
        final decoration = box.decoration as BoxDecoration?;
        return decoration?.border != null;
      }

      ColorFilter? markFilter(String slotId, int set) {
        final filters = find.descendant(
          of: setMark(slotId, set),
          matching: find.byType(ColorFiltered),
        );
        if (filters.evaluate().isEmpty) return null;
        return tester.widget<ColorFiltered>(filters).colorFilter;
      }

      Color gapColor(int index) {
        final bar = tester.widget<Container>(
          find.descendant(
            of: find.byKey(Key('session-rest-gap-$index')),
            matching: find.byType(Container),
          ),
        );
        return bar.color!;
      }

      bool restR(String slotId, int set) {
        return find
            .descendant(
              of: setMark(slotId, set),
              matching: find.byKey(const Key('session-set-rest-r')),
            )
            .evaluate()
            .isNotEmpty;
      }

      const aheadGrey = ColorFilter.mode(paletteAhead, BlendMode.srcIn);

      expect(setMark(a, 1), findsOneWidget);
      expect(setMark(b, 1), findsOneWidget);
      expect(setMark(c, 1), findsOneWidget);
      expect(setMark(c, 2), findsOneWidget);
      expect(setMark(d, 1), findsOneWidget);
      expect(setMark(d, 2), findsOneWidget);
      expect(setMark(d, 3), findsOneWidget);
      expect(find.byKey(const Key('session-rest-gap-2')), findsOneWidget);
      expect(find.byKey(const Key('session-rest-gap-4')), findsNothing);
      expect(find.byKey(const Key('session-rest-gap-6')), findsOneWidget);
      expect(find.byKey(const Key('session-rest-gap-8')), findsNothing);
      expect(find.byKey(const Key('session-rest-gap-10')), findsNothing);
      expect(tester.getSize(setMark(a, 1)), tester.getSize(setMark(c, 2)));
      expect(
        tester.getTopLeft(setMark(b, 1)).dx -
            tester.getTopRight(setMark(a, 1)).dx,
        lessThan(16),
      );
      expect(
        tester.getTopLeft(setMark(c, 1)).dx -
            tester.getTopRight(setMark(b, 1)).dx,
        greaterThan(16),
      );
      expect(currentRing(a, 1), isTrue);
      expect(restR(a, 1), isFalse);
      expect(markFilter(b, 1), aheadGrey);
      expect(markFilter(c, 1), aheadGrey);

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      expect(currentRing(b, 1), isTrue);
      expect(markFilter(a, 1), isNot(aheadGrey));

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      expect(find.text('Rest'), findsWidgets);
      expect(
        find.descendant(
          of: find.byKey(const Key('session-rest-mark')),
          matching: find.text('Rest'),
        ),
        findsOneWidget,
      );
      expect(currentRing(b, 1), isFalse);
      expect(gapColor(2), mendingBlue);
      expect(markFilter(b, 1), isNot(aheadGrey));
      expect(restR(b, 1), isFalse);

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      expect(currentRing(c, 1), isTrue);
      expect(markFilter(c, 2), aheadGrey);
      final firstC = tester.getSize(setMark(c, 1));

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      expect(find.text('Rest'), findsWidgets);
      expect(currentRing(c, 1), isTrue);
      expect(restR(c, 1), isTrue);
      expect(markFilter(c, 2), aheadGrey);
      expect(tester.getSize(setMark(c, 1)), firstC);
      expect(tester.getSize(setMark(c, 2)), firstC);

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      expect(currentRing(c, 2), isTrue);
      expect(restR(c, 1), isFalse);
      expect(restR(c, 2), isFalse);
      expect(markFilter(c, 1), isNot(aheadGrey));

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      expect(find.text('Rest'), findsWidgets);
      expect(currentRing(c, 2), isFalse);
      expect(gapColor(6), mendingBlue);
      expect(restR(c, 2), isFalse);

      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      expect(currentRing(d, 1), isTrue);
      expect(markFilter(d, 2), aheadGrey);
      expect(tester.getSize(setMark(d, 1)), firstC);
    },
  );

  testWidgets('the session bar snaps the current set back into view', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(320, 900));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.text('Toe flex'));
    await tester.pumpAndSettle();
    for (var n = 1; n < 16; n++) {
      await tester.tap(find.byKey(const Key('slot-sets-add')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('slot-apply')));
    await tester.pumpAndSettle();

    final slotId = madeRoutines(model).single.slots.single.id;
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    final bar = find.byKey(const Key('session-round-marks'));
    final first = find.byKey(Key('session-set-mark-$slotId-1'));
    final second = find.byKey(Key('session-set-mark-$slotId-2'));
    final barRect = tester.getRect(bar);
    expect(tester.getRect(second).left, greaterThanOrEqualTo(barRect.left - 1));
    expect(tester.getRect(second).right, lessThanOrEqualTo(barRect.right + 1));
    final firstLeft = tester.getTopLeft(first).dx;

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump();

    expect(tester.getTopLeft(first).dx, closeTo(firstLeft, 1));
    expect(
      tester.getRect(second).left,
      greaterThanOrEqualTo(tester.getRect(bar).left - 1),
    );
    expect(
      tester.getRect(second).right,
      lessThanOrEqualTo(tester.getRect(bar).right + 1),
    );

    Future<void> nextSet() async {
      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('session-next')));
      await tester.pump();
      await tester.pump();
    }

    await nextSet();
    await nextSet();

    final fifth = find.byKey(Key('session-set-mark-$slotId-5'));
    await tester.drag(bar, const Offset(-280, 0));
    await tester.pump();
    expect(tester.getTopLeft(first).dx, lessThan(tester.getTopLeft(bar).dx));
    expect(tester.getRect(fifth).right, lessThan(tester.getRect(bar).left + 1));

    await nextSet();

    final afterRect = tester.getRect(bar);
    final currentRect = tester.getRect(fifth);
    expect(currentRect.left, greaterThanOrEqualTo(afterRect.left - 1));
    expect(currentRect.right, lessThanOrEqualTo(afterRect.right + 1));
    expect(currentRect.center.dx, closeTo(afterRect.center.dx, 8));
  });

  testWidgets('a step that runs 20 minutes asks if you are still exercising', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await startExercise(tester, 'Ankle stretch', celebrate: false);

    clock = clock.add(const Duration(minutes: 19, seconds: 59));
    await tester.pump();
    expect(find.text('Are you still exercising?'), findsNothing);

    clock = clock.add(const Duration(seconds: 1));
    await openIdlePrompt(tester);
    expect(find.text('Are you still exercising?'), findsOneWidget);
    expect(find.byKey(const Key('idle-countdown')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('idle-countdown'))).data,
      '60',
    );
    final still = tester.widget<OutlinedButton>(
      find.byKey(const Key('idle-still')),
    );
    expect(still.style?.shape?.resolve({}), isA<StadiumBorder>());

    clock = clock.add(const Duration(seconds: 1));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('idle-countdown'))).data,
      '59',
    );
  });

  testWidgets('a 15 minute hold asks 60 minutes past its target', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await pushTimedSession(tester, seconds: 15 * 60);

    clock = clock.add(const Duration(minutes: 74));
    await tester.pump();
    expect(find.text('Are you still exercising?'), findsNothing);

    clock = clock.add(const Duration(minutes: 1));
    await openIdlePrompt(tester);
    expect(find.text('Are you still exercising?'), findsOneWidget);
  });

  testWidgets('still exercising keeps the session and asks again later', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await startExercise(tester, 'Ankle stretch', celebrate: false);

    clock = clock.add(const Duration(minutes: 20));
    await openIdlePrompt(tester);
    await tester.tap(find.byKey(const Key('idle-still')));
    await tester.pump();
    expect(find.text('Are you still exercising?'), findsNothing);
    expect(find.byType(SessionPage), findsOneWidget);

    clock = clock.add(const Duration(minutes: 19, seconds: 59));
    await tester.pump();
    expect(find.text('Are you still exercising?'), findsNothing);

    clock = clock.add(const Duration(seconds: 1));
    await openIdlePrompt(tester);
    expect(find.text('Are you still exercising?'), findsOneWidget);
  });

  testWidgets('the idle countdown ends the run and saves reached steps', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    final model = await start(
      tester,
      now: () => clock,
      size: const Size(390, 1400),
    );
    await startExercise(
      tester,
      'Ankle stretch',
      rest: true,
      again: true,
      celebrate: false,
    );
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Rest'), findsNWidgets(2));

    clock = clock.add(const Duration(minutes: 20));
    await openIdlePrompt(tester);
    clock = clock.add(const Duration(seconds: 60));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SessionPage), findsNothing);
    expect(find.text('Are you still exercising?'), findsNothing);
    expect(model.completions, hasLength(1));
    expect(model.completions.single.movementId, 'ankle-stretch');
    expect(model.completions.single.setReps, [30]);
  });

  testWidgets('the idle timeout switch leaves a long step running', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    final model = await start(
      tester,
      now: () => clock,
      size: const Size(390, 1400),
    );
    await model.setIdleTimeout(false);
    await startExercise(tester, 'Ankle stretch', celebrate: false);

    clock = clock.add(const Duration(minutes: 20));
    await tester.pump();
    await tester.pump();
    expect(find.text('Are you still exercising?'), findsNothing);
    expect(find.byType(SessionPage), findsOneWidget);
  });

  testWidgets('the idle prompt waits while the leave dialog is open', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await startExercise(tester, 'Ankle stretch', celebrate: false);
    await tester.pageBack();
    await tester.pump();
    expect(find.text('End exercise?'), findsOneWidget);

    clock = clock.add(const Duration(minutes: 20));
    await tester.pump();
    await tester.pump();
    expect(find.text('Are you still exercising?'), findsNothing);
    expect(find.text('End exercise?'), findsOneWidget);
  });

  testWidgets('backing out of a top tab asks before leaving', (tester) async {
    await start(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Leave Mending?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('stay-in-app')));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Leave Mending?'), findsNothing);

    await openMovement(tester, 'Toe flex');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Leave Mending?'), findsNothing);
    expect(find.byType(MovementPage), findsNothing);
  });

  testWidgets('placing an exercise inserts it at the highlighted gap', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arch roll'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('place-gap-1')), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outline_blank), findsNothing);
    await tester.tap(find.byKey(const Key('place-gap-1')));
    await tester.pump(kDoubleTapTimeout);
    await tester.tap(find.byKey(const Key('place-apply')));
    await tester.pumpAndSettle();

    expect(
      [for (final slot in madeRoutines(model).single.slots) slot.movementId],
      ['toe-flex', 'arch-roll', 'ankle-stretch'],
    );
  });

  testWidgets('a double tap on a gap inserts the pending exercise', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('place-gap-0')));
    await tester.pump(kDoubleTapMinTime);
    await tester.tap(find.byKey(const Key('place-gap-0')));
    await tester.pumpAndSettle();

    expect(
      [for (final slot in madeRoutines(model).single.slots) slot.movementId],
      ['ankle-stretch', 'toe-flex'],
    );
  });

  testWidgets('placing several exercises keeps them together in pick order', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);

    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.tap(find.text('Arch roll'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place-gap-0')));
    await tester.pump(kDoubleTapTimeout);
    await tester.tap(find.byKey(const Key('place-apply')));
    await tester.pumpAndSettle();

    expect(
      [for (final slot in madeRoutines(model).single.slots) slot.movementId],
      ['ankle-stretch', 'arch-roll', 'toe-flex'],
    );
  });

  testWidgets('cancel leaves a pending exercise off the routine', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place-cancel')));
    await tester.pumpAndSettle();

    expect(madeRoutines(model).single.slots, isEmpty);
    expect(find.byKey(const Key('place-at-bottom')), findsNothing);
    expect(find.byKey(const Key('add-routine-slot')), findsOneWidget);
  });

  testWidgets('at the bottom appends the pending exercise', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await tester.tap(find.byKey(const Key('make-routine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('place-at-bottom')), findsOneWidget);
    await placeAtBottom(tester);

    expect(madeRoutines(model).single.slots.single.movementId, 'toe-flex');
    expect(find.byKey(const Key('place-at-bottom')), findsNothing);
  });

  testWidgets('minimize keeps a routine running over the other tabs', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await openAnkleRoutine(tester);
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('session-back')), findsOneWidget);
    expect(find.byKey(const Key('session-minimize')), findsOneWidget);
    expect(find.byIcon(Icons.close_fullscreen), findsNothing);
    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('session-minimize')))
          .style
          ?.side
          ?.resolve(const <WidgetState>{}),
      BorderSide.none,
    );
    await tester.tap(find.byKey(const Key('session-back')));
    await tester.pump();
    expect(find.text('End exercise?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('session-minimize'))).dx,
      greaterThan(tester.getSize(find.byType(SessionPage)).width / 2),
    );
    expect(find.text('Home'), findsNothing);

    clock = clock.add(const Duration(seconds: 8));
    await tester.pump();
    expect(find.text('0:08'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-minimize')));
    await tester.pump();
    expect(find.byKey(const Key('session-pip')), findsOneWidget);
    expect(find.byKey(const Key('session-next')), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(find.byKey(const Key('session-pip-pause')), findsNothing);
    expect(find.byKey(const Key('session-pip-close')), findsNothing);

    clock = clock.add(const Duration(seconds: 4));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('session-pip-clock'))).data,
      '0:12',
    );

    await tester.tap(find.text('History'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('session-pip')), findsOneWidget);
    expect(find.text('History'), findsWidgets);

    await tester.tap(find.byKey(const Key('session-pip')));
    await tester.pump();
    expect(find.byKey(const Key('session-pip-pause')), findsOneWidget);
    expect(find.byKey(const Key('session-pip-close')), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-pip-pause')));
    await tester.pump();
    clock = clock.add(const Duration(seconds: 5));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('session-pip-clock'))).data,
      '0:12',
    );

    await tester.tap(find.byKey(const Key('session-pip-pause')));
    await tester.pump();
    clock = clock.add(const Duration(seconds: 3));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('session-pip-clock'))).data,
      '0:15',
    );

    await tester.tap(find.byKey(const Key('session-pip')));
    await tester.pump();
    expect(find.byKey(const Key('session-next')), findsOneWidget);
    expect(find.text('0:15'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-minimize')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-pip')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-pip-close')));
    await tester.pump();
    expect(find.text('End exercise?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(find.byKey(const Key('session-pip')), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-pip-close')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-discard')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('session-pip')), findsNothing);
    expect(find.byType(SessionPage), findsNothing);
  });

  testWidgets('a minimized hold flashes, and idle expands before asking', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await openAnkleRoutine(tester);
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-minimize')));
    await tester.pump();

    clock = clock.add(const Duration(seconds: 30));
    await tester.pump();
    final pip = tester.widget<Material>(find.byKey(const Key('session-pip')));
    expect(pip.color, paletteHoldLightBackground);

    clock = clock.add(const Duration(minutes: 20));
    await tester.pump();
    await tester.pump();
    expect(find.text('Are you still exercising?'), findsOneWidget);
    expect(find.byKey(const Key('session-next')), findsOneWidget);
    expect(find.byKey(const Key('session-pip')), findsNothing);
  });

  testWidgets('log out asks before ending a minimized run', (tester) async {
    final model = await start(tester, size: const Size(390, 1400));
    await openAnkleRoutine(tester);
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-minimize')));
    await tester.pump();

    await tester.tap(find.text('Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.byKey(const Key('menu-log-out')));
    await tester.tap(find.byKey(const Key('menu-log-out')));
    await tester.pump();
    expect(find.text('End exercise?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(model.signedIn, isTrue);
    expect(find.byKey(const Key('session-pip')), findsOneWidget);

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.byKey(const Key('menu-log-out')));
    await tester.tap(find.byKey(const Key('menu-log-out')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-discard')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(model.signedIn, isFalse);
    expect(find.byKey(const Key('session-pip')), findsNothing);
  });

  testWidgets('picture-in-picture controls hide after five seconds', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 1400));
    await openAnkleRoutine(tester);
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-minimize')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-pip')));
    await tester.pump();
    expect(find.byKey(const Key('session-pip-pause')), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    expect(find.byKey(const Key('session-pip-pause')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('session-pip-pause')), findsNothing);
    expect(find.byKey(const Key('session-pip-close')), findsNothing);
    expect(find.byKey(const Key('session-pip')), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-pip')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-pip-pause')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('session-pip-pause')), findsOneWidget);
    expect(find.byKey(const Key('session-pip-close')), findsOneWidget);
  });

  testWidgets('the minimized rectangle can be dragged and still tapped', (
    tester,
  ) async {
    await start(tester, size: const Size(390, 1400));
    await openAnkleRoutine(tester);
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-minimize')));
    await tester.pump();

    final pip = find.byKey(const Key('session-pip'));
    final before = tester.getTopLeft(pip);
    await tester.drag(pip, const Offset(-80, -80));
    await tester.pump();
    final after = tester.getTopLeft(pip);
    expect(after.dx, lessThan(before.dx));
    expect(after.dy, lessThan(before.dy));

    await tester.tap(pip);
    await tester.pump();
    expect(find.byKey(const Key('session-pip-pause')), findsOneWidget);
    expect(find.byKey(const Key('session-pip-close')), findsOneWidget);
  });

  testWidgets('a finished hold outlines the minimized rectangle', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    await start(tester, now: () => clock, size: const Size(390, 1400));
    await openAnkleRoutine(tester);
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-minimize')));
    await tester.pump();
    clock = clock.add(const Duration(seconds: 30));
    await tester.pump();
    final pipFinder = find.byKey(const Key('session-pip'));
    final pip = tester.widget<Material>(pipFinder);
    final side = (pip.shape! as RoundedRectangleBorder).side;
    expect(side.width, 1);

    final clipFinder = find.byKey(const Key('session-pip-clip-border'));
    final clip = tester.widget<Container>(clipFinder);
    final clipSide = (clip.decoration! as BoxDecoration).border! as Border;
    final box = tester.getRect(clipFinder);
    final shorter = box.width < box.height ? box.width : box.height;
    expect(clipSide.top.color, paletteHoldLightBackground);
    expect(clipSide.top.width, closeTo(shorter * 0.1, 0.5));
    expect(
      tester.getTopLeft(clipFinder).dy,
      greaterThan(
        tester.getBottomLeft(find.byKey(const Key('session-pip-clock'))).dy,
      ),
    );
  });

  testWidgets('the active routine greys finished rows and later edits apply', (
    tester,
  ) async {
    final model = await start(tester, size: const Size(390, 1400));
    await openAnkleRoutine(tester);
    await tester.tap(find.byKey(const Key('add-routine-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toe flex'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-picked')));
    await tester.pumpAndSettle();
    await placeAtBottom(tester);
    await tester.tap(find.byKey(const Key('routine-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('session-minimize')));
    await tester.pump();

    BoxDecoration row(int index) {
      return tester
              .widget<AnimatedContainer>(find.byKey(Key('routine-slot-$index')))
              .decoration
          as BoxDecoration;
    }

    expect(row(0).border, isA<Border>());
    expect(row(1).color, isNot(palettePassedRow));

    final routine = madeRoutines(model).single;
    await model.setSlotCount(routine.id, routine.slots.first.id, 10);
    await model.setSlotCount(routine.id, routine.slots[1].id, 15);
    await tester.pump();

    await tester.tap(find.byKey(const Key('session-pip')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-pip')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(find.text('Target 0:15'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-minimize')));
    await tester.pump();
    expect(row(0).color, palettePassedRow);
    expect(row(1).border, isA<Border>());

    await tester.tap(find.byKey(const Key('session-pip')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-pip')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(model.completions.first.setReps, [30]);
    expect(model.completions.last.setReps, [15]);
  });
}

/// The side label sits on the matching bottom corner of the picture.
void _expectSideCorner(WidgetTester tester, String label) {
  final picture = tester.getRect(find.byType(MovementVisualView));
  final side = tester.getRect(find.text(label));
  final name = tester.getRect(find.text('Step up'));
  expect(side.top, greaterThan(name.bottom));
  expect(side.top, greaterThan(picture.top));
  expect(side.bottom, lessThan(picture.bottom));
  if (label.startsWith('Left')) {
    expect(side.left, closeTo(picture.left + 12, 1));
    expect(side.center.dx, lessThan(picture.center.dx));
  } else {
    expect(side.right, closeTo(picture.right - 12, 1));
    expect(side.center.dx, greaterThan(picture.center.dx));
  }
}

Future<StoreData> _snapshot(MemoryMendingStore store) => store.load();

/// Fine, Sore, and Tight share one line. Hurt kinds are red. Fine is not.
void _expectFeelingLines(WidgetTester tester) {
  final fine = tester.getTopLeft(find.text('Fine')).dy;
  expect(tester.getTopLeft(find.text('Sore')).dy, fine);
  expect(tester.getTopLeft(find.text('Tight')).dy, fine);

  final part = tester.getRect(find.text('Feet'));
  final label = tester.getRect(find.text('How it feels'));
  expect(label.left, greaterThan(part.right));

  ChoiceChip chip(String name) {
    return tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, name));
  }

  expect(chip('Fine').color, isNull);
  expect(chip('Sore').color, isNull);
  final red = chip('sharp').color!.resolve(const {})!;
  expect(red.r, greaterThan(red.g));
  expect(
    tester.widget<Text>(find.textContaining('Did a body part')).style?.fontSize,
    18,
  );
}

Future<void> openAnkleRoutine(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('make-routine')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.byKey(const Key('add-routine-slot')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ankle stretch'));
  await tester.pump();
  await tester.tap(find.byKey(const Key('add-picked')));
  await tester.pumpAndSettle();
  await placeAtBottom(tester);
}

Future<void> openMovement(WidgetTester tester, String name) async {
  await tester.tap(find.text('Exercises'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await revealExercise(tester, name);
  await tester.tap(find.text(name));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> startExercise(
  WidgetTester tester,
  String name, {
  bool rest = false,
  bool again = false,
  bool celebrate = true,
}) async {
  await openMovement(tester, name);
  await pushExerciseSession(
    tester,
    rest: rest,
    again: again,
    celebrate: celebrate,
  );
}

/// One exercise, then an optional rest, then the same exercise again.
List<SessionPlanStep> movementSteps(
  MovementType movement,
  MyExercise? exercise, {
  bool rest = false,
  bool again = false,
}) {
  return routinePlaySteps(
    slots: [
      RoutineSlot.exercise(id: 'solo', movementId: movement.id),
      if (rest) const RoutineSlot.rest(id: 'rest'),
      if (again) RoutineSlot.exercise(id: 'again', movementId: movement.id),
    ],
    rounds: 1,
    movementFor: (id) => id == movement.id ? movement : null,
    exerciseFor: (_) => exercise,
  );
}

Future<void> openIdlePrompt(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Future<void> pushTimedSession(
  WidgetTester tester, {
  required int seconds,
}) async {
  await openMovement(tester, 'Ankle stretch');
  final context = tester.element(find.byType(MovementPage));
  final model = MendingScope.of(context);
  final movement = model.catalog.find('ankle-stretch')!;
  unawaited(
    Navigator.of(context).push<SessionStepResult>(
      MaterialPageRoute<SessionStepResult>(
        settings: const RouteSettings(name: sessionRouteName),
        builder: (_) => SessionPage.routine(
          steps: [
            SessionPlanStep.exercise(
              movement: movement,
              count: seconds,
              timed: true,
              setNumber: 1,
              setCount: 1,
            ),
          ],
          routineName: movement.name,
          routineId: null,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> pushExerciseSession(
  WidgetTester tester, {
  bool rest = false,
  bool again = false,
  bool celebrate = true,
}) async {
  final context = tester.element(find.byType(MovementPage));
  final model = MendingScope.of(context);
  final movement = model.catalog.find(
    tester.widget<MovementPage>(find.byType(MovementPage)).movement.id,
  )!;
  final exercise = model.findExercise(movement.id);
  final steps = movementSteps(movement, exercise, rest: rest, again: again);
  final navigator = Navigator.of(context);
  unawaited(() async {
    final result = await navigator.push<SessionStepResult>(
      MaterialPageRoute<SessionStepResult>(
        settings: const RouteSettings(name: sessionRouteName),
        builder: (_) => SessionPage.routine(
          steps: steps,
          routineName: movement.name,
          routineId: null,
        ),
      ),
    );
    if (!celebrate || result == null) return;
    await navigator.push(
      celebrationRoute(
        movementId: result.movementId,
        movementName: result.movementName,
        setReps: result.setReps,
      ),
    );
  }());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// Steps the exercises list. A drag flings past a row that sits just off screen.
Future<void> revealExercise(WidgetTester tester, String name) async {
  final list = find.descendant(
    of: find.byKey(const Key('exercise-list')),
    matching: find.byType(Scrollable),
  );
  final target = find.text(name);
  final position = tester.state<ScrollableState>(list).position;
  for (var i = 0; i < 80 && target.evaluate().isEmpty; i++) {
    if (position.pixels >= position.maxScrollExtent) break;
    position.jumpTo((position.pixels + 160).clamp(0, position.maxScrollExtent));
    await tester.pump();
  }
  await tester.ensureVisible(target);
  await tester.pump();
}

Future<void> _holdDrag(WidgetTester tester, Finder from, Finder to) async {
  final gesture = await tester.startGesture(tester.getCenter(from));
  await tester.pump(kLongPressTimeout);
  await tester.pump();
  await gesture.moveTo(tester.getCenter(to));
  await tester.pump();
  await gesture.moveTo(tester.getCenter(to));
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}
