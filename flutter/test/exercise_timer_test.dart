import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/buzz.dart';
import 'package:mending/data/catalog.dart';
import 'package:mending/data/exercise_timer.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/completion.dart';
import 'package:mending/domain/exercise_timer.dart';
import 'package:mending/domain/profile.dart';
import 'package:mending/domain/routine.dart';
import 'package:mending/domain/session_plan.dart';
import 'package:mending/main.dart';
import 'package:mending/state/app_model.dart';
import 'package:mending/state/mending_scope.dart';
import 'package:mending/ui/movement_page.dart';
import 'package:mending/ui/session_page.dart';

import 'test_catalog.dart';

void main() {
  final start = DateTime(2026, 11, 25, 8);

  test('a hold counts up to its length, and a rep set does not end', () {
    final hold = phoneTimer(
      enabled: true,
      name: 'Ankle stretch',
      resting: false,
      timed: true,
      seconds: 30,
      setStartedAt: start,
      restStartedAt: null,
      restEndsAt: null,
      lockScreen: true,
      statusBar: false,
    );
    expect(hold!.label, 'Exercising');
    expect(hold.endsAt, start.add(const Duration(seconds: 30)));
    expect(hold.statusBar, isFalse);

    final reps = phoneTimer(
      enabled: true,
      name: 'Arch roll',
      resting: false,
      timed: false,
      seconds: 10,
      setStartedAt: start,
      restStartedAt: null,
      restEndsAt: null,
      lockScreen: true,
      statusBar: true,
    );
    expect(reps!.label, 'Set');
    expect(reps.endsAt, isNull);
  });

  test('rest replaces the set, and a disabled timer clears', () {
    final rest = phoneTimer(
      enabled: true,
      name: 'Ankle stretch',
      resting: true,
      timed: true,
      seconds: 30,
      setStartedAt: start,
      restStartedAt: start,
      restEndsAt: start.add(const Duration(seconds: 45)),
      lockScreen: false,
      statusBar: true,
    );
    expect(rest!.label, 'Rest');
    expect(rest.startedAt, start);
    expect(rest.endsAt, start.add(const Duration(seconds: 45)));
    expect(rest.lockScreen, isFalse);

    expect(
      phoneTimer(
        enabled: false,
        name: 'Ankle stretch',
        resting: false,
        timed: true,
        seconds: 30,
        setStartedAt: start,
        restStartedAt: null,
        restEndsAt: null,
        lockScreen: true,
        statusBar: true,
      ),
      isNull,
    );
  });

  test('placement names only the surfaces this phone will use', () {
    expect(
      timerPlacement(
        enabled: false,
        notificationsAllowed: true,
        canPromote: true,
        lockScreen: true,
        statusBar: true,
      ),
      'The exercise timer stays in the app.',
    );
    expect(
      timerPlacement(
        enabled: true,
        notificationsAllowed: false,
        canPromote: false,
        lockScreen: true,
        statusBar: true,
      ),
      'Android asks to show notifications the first time an exercise starts.',
    );
    expect(
      timerPlacement(
        enabled: true,
        notificationsAllowed: true,
        canPromote: true,
        lockScreen: true,
        statusBar: true,
      ),
      'The time shows in the status bar, on the Lock Screen, and in the notification panel.',
    );
    expect(
      timerPlacement(
        enabled: true,
        notificationsAllowed: true,
        canPromote: false,
        lockScreen: true,
        statusBar: true,
      ),
      'The time shows on the Lock Screen and in the notification panel.',
    );
    expect(
      timerPlacement(
        enabled: true,
        notificationsAllowed: true,
        canPromote: true,
        lockScreen: false,
        statusBar: false,
      ),
      'The time shows in the notification panel.',
    );
  });

  testWidgets('each set and each rest starts its own timer', (tester) async {
    final shown = <PhoneTimer?>[];
    final previous = showExerciseTimer;
    showExerciseTimer = (timer) async {
      shown.add(timer);
      return false;
    };
    addTearDown(() => showExerciseTimer = previous);

    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime(2026, 11, 25, 8);
    final model = AppModel(
      store: MemoryMendingStore(
        StoreData(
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
      ),
      catalog: testCatalog,
      now: () => now,
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Exercises'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('Ankle stretch'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final context = tester.element(find.byType(MovementPage));
    final movement = MendingScope.of(context).catalog.find('ankle-stretch')!;
    final steps = routinePlaySteps(
      slots: [
        RoutineSlot.exercise(id: 'hold', movementId: movement.id),
        const RoutineSlot.rest(id: 'rest'),
        RoutineSlot.exercise(id: 'again', movementId: movement.id),
      ],
      rounds: 1,
      movementFor: (id) => id == movement.id ? movement : null,
      exerciseFor: (type) => MendingScope.of(context).findExercise(type.id),
    );
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: sessionRouteName),
          builder: (_) => SessionPage.routine(
            steps: steps,
            routineName: movement.name,
            routineId: null,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(shown, isNotEmpty);
    expect(shown.last!.name, 'Ankle stretch');
    expect(shown.last!.label, 'Exercising');
    expect(shown.last!.startedAt, now);
    expect(shown.last!.endsAt, now.add(const Duration(seconds: 30)));

    await tester.tap(find.byKey(const Key('session-reps-remove')));
    await tester.pump();
    expect(shown.last!.endsAt, now.add(const Duration(seconds: 25)));

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(shown.last!.label, 'Rest');
    expect(shown.last!.endsAt, now.add(const Duration(seconds: 30)));

    await tester.tap(find.byKey(const Key('add-rest')));
    await tester.pump();
    expect(shown.last!.endsAt, now.add(const Duration(seconds: 35)));

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(shown.last!.label, 'Exercising');
    expect(shown.last!.startedAt, now);
    expect(shown.last!.endsAt, now.add(const Duration(seconds: 30)));

    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(shown.last, isNull);
  });

  testWidgets('a rep set starts a phone timer with no end', (tester) async {
    final shown = <PhoneTimer?>[];
    final previous = showExerciseTimer;
    showExerciseTimer = (timer) async {
      shown.add(timer);
      return false;
    };
    addTearDown(() => showExerciseTimer = previous);

    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime(2026, 11, 25, 8);
    final model = AppModel(
      store: MemoryMendingStore(
        StoreData(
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
      ),
      catalog: testCatalog,
      now: () => now,
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Exercises'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('Flat-ground heel raises'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Flat-ground heel raises'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final context = tester.element(find.byType(MovementPage));
    final movement = MendingScope.of(
      context,
    ).catalog.find('flat-ground-heel-raises')!;
    expect(movement.timed, isFalse);
    final steps = routinePlaySteps(
      slots: [RoutineSlot.exercise(id: 'reps', movementId: movement.id)],
      rounds: 1,
      movementFor: (id) => id == movement.id ? movement : null,
      exerciseFor: (type) => MendingScope.of(context).findExercise(type.id),
    );
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: sessionRouteName),
          builder: (_) => SessionPage.routine(
            steps: steps,
            routineName: movement.name,
            routineId: null,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(shown, isNotEmpty);
    expect(shown.last!.name, 'Flat-ground heel raises');
    expect(shown.last!.label, 'Set');
    expect(shown.last!.startedAt, now);
    expect(shown.last!.endsAt, isNull);
    expect(find.byKey(const Key('set-elapsed')), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.byKey(const Key('set-ready')), findsNothing);
  });

  testWidgets('a timed hold arms the phone alert when it starts', (
    tester,
  ) async {
    final armed = <DateTime>[];
    var cancelled = 0;
    final previousShow = showExerciseTimer;
    final previousArm = scheduleHoldAlert;
    final previousCancel = cancelHoldAlert;
    showExerciseTimer = (timer) async => false;
    scheduleHoldAlert =
        ({
          required endsAt,
          required name,
          required vibrate,
          required sound,
          required soundUri,
        }) async {
          armed.add(endsAt);
          expect(name, 'Ankle stretch');
          expect(vibrate, isTrue);
          return true;
        };
    cancelHoldAlert = () async {
      cancelled += 1;
    };
    addTearDown(() {
      showExerciseTimer = previousShow;
      scheduleHoldAlert = previousArm;
      cancelHoldAlert = previousCancel;
    });

    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime(2026, 11, 25, 8);
    final model = AppModel(
      store: MemoryMendingStore(
        StoreData(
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
      ),
      catalog: testCatalog,
      now: () => now,
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Exercises'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('Ankle stretch'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final context = tester.element(find.byType(MovementPage));
    final movement = MendingScope.of(context).catalog.find('ankle-stretch')!;
    final steps = routinePlaySteps(
      slots: [
        RoutineSlot.exercise(id: 'hold', movementId: movement.id),
        const RoutineSlot.rest(id: 'rest'),
      ],
      rounds: 1,
      movementFor: (id) => id == movement.id ? movement : null,
      exerciseFor: (type) => MendingScope.of(context).findExercise(type.id),
    );
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: sessionRouteName),
          builder: (_) => SessionPage.routine(
            steps: steps,
            routineName: movement.name,
            routineId: null,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(armed, isNotEmpty);
    expect(armed.last, now.add(const Duration(seconds: 30)));

    await tester.tap(find.byKey(const Key('session-reps-remove')));
    await tester.pump();
    expect(armed.last, now.add(const Duration(seconds: 25)));

    final beforeRest = cancelled;
    await tester.tap(find.byKey(const Key('session-next')));
    await tester.pump();
    expect(cancelled, greaterThan(beforeRest));
  });

  testWidgets('a timed hold that finishes in the foreground cancels the phone alert', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 25, 8);
    var cancelled = 0;
    final previousShow = showExerciseTimer;
    final previousArm = scheduleHoldAlert;
    final previousCancel = cancelHoldAlert;
    final previousBuzz = buzzPhone;
    showExerciseTimer = (timer) async => false;
    scheduleHoldAlert =
        ({
          required endsAt,
          required name,
          required vibrate,
          required sound,
          required soundUri,
        }) async => true;
    cancelHoldAlert = () async {
      cancelled += 1;
    };
    buzzPhone = () async {};
    addTearDown(() {
      showExerciseTimer = previousShow;
      scheduleHoldAlert = previousArm;
      cancelHoldAlert = previousCancel;
      buzzPhone = previousBuzz;
    });

    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final model = AppModel(
      store: MemoryMendingStore(
        StoreData(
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
      ),
      catalog: testCatalog,
      now: () => clock,
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Exercises'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('Ankle stretch'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Ankle stretch'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final context = tester.element(find.byType(MovementPage));
    final movement = MendingScope.of(context).catalog.find('ankle-stretch')!;
    final steps = routinePlaySteps(
      slots: [
        RoutineSlot.exercise(id: 'hold', movementId: movement.id),
        const RoutineSlot.rest(id: 'rest'),
      ],
      rounds: 1,
      movementFor: (id) => id == movement.id ? movement : null,
      exerciseFor: (type) => MendingScope.of(context).findExercise(type.id),
    );
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: sessionRouteName),
          builder: (_) => SessionPage.routine(
            steps: steps,
            routineName: movement.name,
            routineId: null,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final beforeFinish = cancelled;
    clock = clock.add(const Duration(seconds: 30));
    await tester.pump();
    expect(cancelled, greaterThan(beforeFinish));
  });
}
