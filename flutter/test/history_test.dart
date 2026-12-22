import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/catalog.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/body_area.dart';
import 'package:mending/domain/completion.dart';
import 'package:mending/domain/profile.dart';
import 'package:mending/domain/review_prompt.dart';
import 'package:mending/domain/routine.dart';
import 'package:mending/domain/sensation.dart';
import 'package:mending/domain/weight_unit.dart';
import 'package:mending/main.dart';
import 'package:mending/state/app_model.dart';
import 'package:mending/ui/body_area_icon.dart';
import 'package:mending/ui/history_page.dart';
import 'package:mending/ui/theme.dart';

import 'test_catalog.dart';

void main() {
  final now = DateTime(2026, 11, 25, 18);

  Completion session(String movementId, DateTime at) {
    return Completion(
      user: melissaProfileId,
      movementId: movementId,
      completedAt: at,
      sets: 1,
      reps: 10,
    );
  }

  StoreData logged(List<Completion> rows) {
    return StoreData(
      initialized: true,
      exercises: seedExercises(testCatalog),
      completions: rows,
      reviews: const [],
      skippedReviewSession: null,
    );
  }

  Future<AppModel> start(WidgetTester tester, StoreData initial) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final model = AppModel(
      store: MemoryMendingStore(initial),
      catalog: testCatalog,
      now: () => now,
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return model;
  }

  Future<void> openHistory(WidgetTester tester) async {
    await tester.tap(find.text('History'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the day clock follows the 24-hour switch', (tester) async {
    final model = await start(
      tester,
      logged([session('toe-flex', DateTime(2026, 11, 25, 15, 4))]),
    );
    await openHistory(tester);
    await tester.tap(find.byKey(const ValueKey('history-day-2026-11-25')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('history-expand-toe-flex')));
    await tester.pump();
    expect(find.text('15:04'), findsOneWidget);

    await model.setUse24Hour(false);
    await tester.pump();
    expect(find.text('3:04 PM'), findsOneWidget);
    expect(find.text('15:04'), findsNothing);
  });

  testWidgets('one circle opens the editor and delete asks first', (
    tester,
  ) async {
    final model = await start(
      tester,
      logged([session('toe-flex', DateTime(2026, 11, 25, 8))]),
    );
    await openHistory(tester);

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('history-day-2026-11-25')),
        matching: find.byType(HistoryMark),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('history-day-2026-11-25')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('history-day-zoom')), findsOneWidget);
    expect(find.text('10 s · 1 exercise'), findsOneWidget);
    await tester.tap(find.byKey(const Key('history-expand-toe-flex')));
    await tester.pump();
    expect(find.text('1 set · 10 s'), findsOneWidget);
    await tester.tap(find.byTooltip('More'));
    await tester.pump();
    expect(find.text('1 set · 15 s'), findsOneWidget);
    expect(find.text('15 s · 1 exercise'), findsOneWidget);
    await tester.tap(find.text('08:00'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Sets'), findsOneWidget);
    expect(find.text('Hold'), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-delete')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Delete this exercise?'), findsOneWidget);
    expect(model.completions, hasLength(1));

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Delete this exercise?'), findsNothing);
    expect(model.completions, hasLength(1));
    expect(find.text('Save'), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-delete')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(model.completions, isEmpty);
    expect(model.deleted, hasLength(1));
    expect(find.byType(HistoryMark), findsNothing);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-advanced')));
    await tester.tap(find.byKey(const Key('menu-advanced')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-trash')));
    await tester.tap(find.byKey(const Key('menu-trash')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing deleted in the last 7 days.'), findsNothing);
    expect(find.text('Exercise'), findsNothing);
    await tester.tap(find.text('Restore'));
    await tester.pump();

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(model.completions, hasLength(1));
    expect(model.deleted, isEmpty);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('history-day-2026-11-25')),
        matching: find.byType(HistoryMark),
      ),
      findsOneWidget,
    );
  });

  testWidgets('several circles on a day open that day', (tester) async {
    final model = await start(
      tester,
      logged([
        session('toe-flex', DateTime(2026, 11, 25, 8)),
        session('arch-roll', DateTime(2026, 11, 25, 9)),
      ]),
    );
    await openHistory(tester);

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('December 2026'), findsNothing);
    expect(find.text('January 2027'), findsNothing);
    final day = find.byKey(const ValueKey('history-day-2026-11-25'));
    expect(tester.getSize(day).height, greaterThan(tester.getSize(day).width));
    expect(
      find.descendant(of: day, matching: find.byType(HistoryMark)),
      findsNWidgets(2),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 1600));
    await tester.pump();
    expect(find.text('October 2026'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1600));
    await tester.pump();
    expect(find.text('Month'), findsOneWidget);
    await tester.tap(find.byKey(const Key('history-mode')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Week'), findsOneWidget);
    expect(find.text('Last 3 days'), findsOneWidget);
    expect(find.text('Day'), findsNothing);
    await tester.tap(find.byKey(const Key('history-view-week')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(HistoryMark), findsNWidgets(2));
    for (final label in const [
      'Sun Nov 22',
      'Mon Nov 23',
      'Tue Nov 24',
      'Wed Nov 25',
      'Thu Nov 26',
      'Fri Nov 27',
      'Sat Nov 28',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('history-day-2026-11-22')),
        matching: find.text('November'),
      ),
      findsOneWidget,
    );
    final weekBreak = find.byKey(
      const ValueKey('history-week-break-2026-11-28'),
    );
    expect(weekBreak, findsOneWidget);
    expect(tester.getSize(weekBreak).height, 6);

    await tester.tap(find.byKey(const Key('history-mode')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('history-view-last3')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(HistoryMark), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('history-day-2026-11-23')),
        matching: find.text('November'),
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('history-week-break-2026-11-21')),
      -300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      tester
          .getSize(find.byKey(const ValueKey('history-week-break-2026-11-21')))
          .height,
      6,
    );

    await tester.tap(find.byKey(const Key('history-mode')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('history-view-month')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byKey(const ValueKey('history-day-2026-11-25')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('history-day-zoom')), findsOneWidget);
    expect(find.text('Nov 25'), findsOneWidget);
    expect(find.text('20 s · 2 exercises'), findsOneWidget);
    await tester.tap(find.byKey(const Key('history-expand-toe-flex')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('history-expand-arch-roll')));
    await tester.pump();
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    expect(find.byType(Checkbox), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('history-select-all')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('selection-delete')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Delete the selected exercises?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('history-delete-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(model.completions, isEmpty);

    await tester.tap(find.byKey(const Key('selection-undo')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(model.completions, hasLength(2));
  });

  testWidgets('many marks fill the day box', (tester) async {
    await start(
      tester,
      logged([
        for (var minute = 0; minute < 12; minute++)
          session('toe-flex', DateTime(2026, 11, 25, 8, minute)),
      ]),
    );
    await openHistory(tester);
    final day = find.byKey(const ValueKey('history-day-2026-11-25'));
    final mark = find.descendant(of: day, matching: find.byType(HistoryMark));
    expect(mark, findsOneWidget);
    final cell = tester.getRect(day);
    final box = tester.getRect(mark);
    expect(box.center.dx, closeTo(cell.center.dx, 8));
    expect(box.top, greaterThan(cell.top));
    expect(box.bottom, lessThan(cell.bottom));
  });

  testWidgets('track saves a feeling for a body part not exercised', (
    tester,
  ) async {
    final model = await start(
      tester,
      logged([session('toe-flex', DateTime(2026, 11, 25, 8))]),
    );
    await openHistory(tester);
    await tester.tap(find.byKey(const ValueKey('history-day-2026-11-25')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('history-select-all')), findsOneWidget);
    await tester.tap(find.byKey(const Key('history-track')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Nov 25'), findsWidgets);

    await tester.tap(find.text('Neck'));
    await tester.pump();
    await tester.tap(find.text('Sore'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('track-save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final review = model.reviews.single;
    expect(review.area, BodyArea.neck);
    expect(review.sensation, Sensation.sore);
    expect(review.movementId, isEmpty);
    expect(sessionKeyFor(review.exercisedAt), '2026-11-25');
    expect(model.completions, hasLength(1));
  });

  testWidgets('today scrolls the calendar back', (tester) async {
    await start(tester, logged(const []));
    await openHistory(tester);
    final slot = find.byKey(const Key('history-today-slot'));
    expect(tester.widget<Visibility>(slot).visible, isFalse);
    final toolbar = tester.getSize(find.byKey(const Key('history-toolbar')));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<Visibility>(slot).visible, isTrue);
    expect(
      tester.getSize(find.byKey(const Key('history-toolbar'))).height,
      toolbar.height,
    );
    final row = tester.getRect(find.byKey(const Key('history-toolbar')));
    final today = tester.getRect(find.byKey(const Key('history-today')));
    final mode = tester.getRect(find.byKey(const Key('history-mode')));
    expect(today.left, greaterThan(mode.right));
    expect(today.right, closeTo(row.right, 1));

    await tester.tap(find.byKey(const Key('history-today')));
    await tester.pumpAndSettle();
    expect(tester.widget<Visibility>(slot).visible, isFalse);
    expect(
      tester.getSize(find.byKey(const Key('history-toolbar'))).height,
      toolbar.height,
    );
  });

  testWidgets('a day stays one exercise and marks left and right', (
    tester,
  ) async {
    Completion sided(SlotSide? side, int hour) {
      return Completion(
        user: melissaProfileId,
        movementId: 'toe-flex',
        completedAt: DateTime(2026, 11, 25, hour),
        sets: 1,
        reps: 10,
        side: side,
      );
    }

    await start(
      tester,
      logged([
        sided(SlotSide.left, 8),
        sided(SlotSide.right, 9),
        sided(SlotSide.both, 10),
        sided(null, 11),
      ]),
    );
    await openHistory(tester);
    await tester.tap(find.byKey(const ValueKey('history-day-2026-11-25')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('history-expand-toe-flex')), findsOneWidget);
    await tester.tap(find.byKey(const Key('history-expand-toe-flex')));
    await tester.pump();
    expect(find.text('L'), findsOneWidget);
    expect(find.text('R'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('11:00'), findsOneWidget);
  });

  testWidgets('history shows weight and the editor can change it', (
    tester,
  ) async {
    final kg = kilogramsFrom(20, WeightUnit.lb);
    final model = await start(
      tester,
      logged([
        Completion(
          id: 'weighted',
          user: melissaProfileId,
          movementId: 'toe-flex',
          completedAt: DateTime(2026, 11, 25, 8),
          sets: 1,
          reps: 10,
          weight: kg,
        ),
      ]),
    );
    await openHistory(tester);
    await tester.tap(find.byKey(const ValueKey('history-day-2026-11-25')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('history-expand-toe-flex')));
    await tester.pump();
    expect(find.text('20 lb'), findsOneWidget);

    await tester.tap(find.text('08:00'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('history-weight-field')), findsOneWidget);
    expect(find.byKey(const Key('history-weight-assisted')), findsNothing);
    await tester.enterText(find.byKey(const Key('history-weight-field')), '15');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      model.completions.single.weight,
      closeTo(kilogramsFrom(15, WeightUnit.lb), 0.001),
    );
    expect(find.text('15 lb'), findsOneWidget);
  });

  test('a saved negative weight loads as the same amount', () {
    expect(weightFromJson(-4.5), 4.5);
    expect(
      Completion.fromJson({
        'id': 'old',
        'movementId': 'toe-flex',
        'completedAt': '2026-11-25T14:00:00.000Z',
        'sets': 1,
        'reps': 10,
        'weight': -4.5,
      }).weight,
      4.5,
    );
    expect(
      RoutineSlot.fromJson({
        'id': 'slot-old',
        'movementId': 'toe-flex',
        'weight': -9.07,
      }).weight,
      9.07,
    );
  });

  testWidgets('history text stays light in dark mode', (tester) async {
    await start(
      tester,
      logged([
        session('toe-flex', DateTime(2026, 11, 25, 8)),
      ]).copyWith(darkMode: true),
    );
    await openHistory(tester);

    expect(
      tester.widget<Text>(find.text('November 2026')).style?.color,
      MendingColors.dark.ink,
    );
    final dayNumber = find.descendant(
      of: find.byKey(const ValueKey('history-day-2026-11-24')),
      matching: find.text('24'),
    );
    expect(tester.widget<Text>(dayNumber).style?.color, MendingColors.dark.ink);
  });

  testWidgets('the month hides the extra week and snaps by one week', (
    tester,
  ) async {
    await start(tester, logged(const []));
    await openHistory(tester);
    final november = find.byKey(const ValueKey('history-month-2026-11'));
    expect(
      find.descendant(of: november, matching: find.text('6')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: november, matching: find.text('1')),
      findsNWidgets(2),
    );

    final calendar = find.byType(CustomScrollView);
    final weekRow = tester
        .getSize(find.byKey(const ValueKey('history-day-2026-11-01')))
        .height;
    final title = tester.getTopLeft(find.text('November 2026')).dy;
    await tester.timedDrag(
      calendar,
      Offset(0, weekRow / 0.6 * 0.75),
      const Duration(milliseconds: 1000),
    );
    await tester.pumpAndSettle();

    final scroll = tester.widget<CustomScrollView>(calendar).controller!;
    expect(scroll.offset, closeTo(-weekRow, 8));
    expect(find.text('November 2026'), findsOneWidget);
    final viewTop = tester.getTopLeft(calendar).dy;
    final viewBottom = viewTop + tester.getSize(calendar).height;
    final novemberTop = tester.getTopLeft(find.text('November 2026')).dy;
    expect(novemberTop, greaterThan(title));
    expect(novemberTop, inInclusiveRange(viewTop - 1, viewBottom));
  });

  testWidgets('one mark per exercise, thumbnail or body icon', (tester) async {
    await start(
      tester,
      logged([
        session('toe-flex', DateTime(2026, 11, 25, 8)),
        session('toe-flex', DateTime(2026, 11, 25, 8, 30)),
        session('arch-roll', DateTime(2026, 11, 25, 9)),
        session('arch-dome', DateTime(2026, 11, 25, 10)),
        session('toe-yoga', DateTime(2026, 11, 25, 11)),
      ]),
    );
    await openHistory(tester);

    Future<void> expectDayMarks() async {
      final day = find.byKey(const ValueKey('history-day-2026-11-25'));
      expect(
        find.descendant(of: day, matching: find.byType(HistoryMark)),
        findsNWidgets(4),
      );
      expect(
        find.descendant(
          of: day,
          matching: find.image(
            const AssetImage('assets/visuals/thumbnails/toe-flex.jpg'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: day,
          matching: find.image(
            const AssetImage('assets/visuals/thumbnails/arch-roll.jpg'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: day, matching: find.byType(BodyAreaIcon)),
        findsNWidgets(2),
      );
    }

    await expectDayMarks();
    await tester.tap(find.byKey(const Key('history-mode')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('history-view-week')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectDayMarks();
    await tester.tap(find.byKey(const Key('history-mode')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('history-view-last3')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectDayMarks();
  });

  testWidgets('opening history again starts at today', (tester) async {
    await start(tester, logged(const []));
    await openHistory(tester);
    final slot = find.byKey(const Key('history-today-slot'));

    Future<void> leaveAndReturn() async {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1600));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<Visibility>(slot).visible, isTrue);

      await tester.tap(find.text('Home'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('History'));
      await tester.pump();
    }

    await leaveAndReturn();
    expect(tester.widget<Visibility>(slot).visible, isFalse);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Month'), findsOneWidget);
    var scroll = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
    expect(scroll.controller!.offset.abs(), lessThan(24));

    await tester.tap(find.byKey(const Key('history-mode')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('history-view-week')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await leaveAndReturn();
    expect(tester.widget<Visibility>(slot).visible, isFalse);
    expect(find.text('Week'), findsOneWidget);
    expect(find.text('Wed Nov 25'), findsOneWidget);
    scroll = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
    expect(scroll.controller!.offset.abs(), lessThan(24));
  });
}
