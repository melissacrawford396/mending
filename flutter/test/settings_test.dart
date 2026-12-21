import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/alert_mode.dart';
import 'package:mending/domain/completion.dart';
import 'package:mending/domain/data_export.dart';
import 'package:mending/domain/tab_icon_size.dart';
import 'package:mending/domain/text_size.dart';
import 'package:mending/domain/weight_unit.dart';
import 'package:mending/domain/my_exercise.dart';
import 'package:mending/domain/profile.dart';
import 'package:mending/domain/routine.dart';
import 'package:mending/main.dart';
import 'package:mending/state/app_model.dart';
import 'package:mending/ui/home_page.dart';
import 'package:mending/ui/share_export.dart';
import 'package:mending/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('switching units converts the shown weight', () {
    final kg = kilogramsFrom(10, WeightUnit.lb);
    expect(formatWeight(kg, WeightUnit.lb), '10 lb');
    expect(formatWeight(kg, WeightUnit.kg), '4.5 kg');
    expect(formatWeight(-kg, WeightUnit.lb), '10 lb');
  });

  test('shortDate follows 24-hour and 12-hour clocks', () {
    final evening = DateTime(2026, 11, 2, 18, 30);
    final midnight = DateTime(2026, 11, 2, 0, 5);
    final noon = DateTime(2026, 11, 2, 12);
    expect(shortDate(evening), 'Nov 2 · 18:30');
    expect(shortDate(evening, use24Hour: false), 'Nov 2 · 6:30 PM');
    expect(shortDate(midnight, use24Hour: false), 'Nov 2 · 12:05 AM');
    expect(shortDate(noon, use24Hour: false), 'Nov 2 · 12:00 PM');
  });

  test('days logged counts distinct local days', () async {
    final model = AppModel(
      store: MemoryMendingStore(
        StoreData(
          initialized: true,
          exercises: const [],
          completions: [
            Completion(
              user: melissaProfileId,
              movementId: 'arch-roll',
              completedAt: DateTime(2026, 11, 1, 8),
              sets: 1,
              reps: 10,
            ),
            Completion(
              user: melissaProfileId,
              movementId: 'arch-roll',
              completedAt: DateTime(2026, 11, 1, 21),
              sets: 1,
              reps: 8,
            ),
            Completion(
              user: melissaProfileId,
              movementId: 'toe-flex',
              completedAt: DateTime(2026, 11, 2, 18, 30),
              sets: 2,
              reps: 6,
            ),
          ],
          reviews: const [],
          skippedReviewSession: null,
        ),
      ),
      catalog: testCatalog,
    );
    await model.load();
    expect(model.daysLogged(), 2);
  });

  test('export json keeps working-exercise overrides and completions', () {
    final json = dataExportJson(
      exercises: const [
        MyExercise(
          user: melissaProfileId,
          movementId: 'arch-roll',
          setsOverride: 3,
          repsOverride: 12,
          frequencyOverride: 2,
          starred: true,
        ),
      ],
      completions: [
        Completion(
          user: melissaProfileId,
          movementId: 'arch-roll',
          completedAt: DateTime.utc(2026, 11, 2, 18, 30),
          sets: 2,
          reps: 6,
        ),
      ],
      animation: const {
        'buttonPerSecond': 1.0,
        'backgroundPerSecond': 0.0,
        'buttonColor': '#148F4A',
        'buttonFlashColor': '#F4FFF8',
        'backgroundColor': '#A8E6C3',
        'backgroundFlashColor': '#F4F6FB',
        'textColor': '#FFFFFF',
      },
    );
    expect(json, contains('"setsOverride": 3'));
    expect(json, contains('"buttonPerSecond": 1.0'));
    expect(json, contains('"textColor": "#FFFFFF"'));
    expect(json, contains('"repsOverride": 12'));
    expect(json, contains('"frequencyOverride": 2'));
    expect(json, contains('"starred": true'));
    expect(json, contains('"movementId": "arch-roll"'));
    expect(json, contains('"setReps": ['));
  });

  test(
    'saved settings reload, and missing fields stay at the defaults',
    () async {
      final fresh = StoreData.fromJson({
        'initialized': true,
        'exercises': [],
        'completions': [],
        'reviews': [],
      });
      expect(fresh.use24Hour, isTrue);
      expect(fresh.darkMode, isFalse);
      expect(fresh.weightUnit, WeightUnit.lb);
      expect(fresh.idleTimeout, isTrue);
      expect(fresh.textSize, defaultTextSize);
      expect(fresh.tabIconSize, defaultTabIconSize);
      expect(fresh.alert, AlertMode.vibrate);
      expect(fresh.alertSound, isEmpty);
      expect(
        StoreData.fromJson({
          'initialized': true,
          'exercises': [],
          'completions': [],
          'reviews': [],
          'vibrate': false,
        }).alert,
        AlertMode.off,
      );
      expect(fresh.exerciseTimer, isTrue);
      expect(fresh.timerLockScreen, isTrue);
      expect(fresh.timerStatusBar, isTrue);
      expect(fresh.signedIn, isTrue);
      expect(fresh.liabilityAgreed, isFalse);
      expect(fresh.hold.buttonPerSecond, 0.25);
      expect(fresh.hold.backgroundPerSecond, 0);
      expect(fresh.hold.buttonColor, isNull);

      SharedPreferences.setMockInitialValues({});
      final model = AppModel(store: PrefsMendingStore(), catalog: testCatalog);
      await model.load();
      await model.setUse24Hour(false);
      await model.setDarkMode(true);
      await model.setWeightUnit(WeightUnit.kg);
      await model.setIdleTimeout(false);
      await model.setTextSize(textSizeScales.length - 1);
      await model.setTabIconSize(tabIconScales.length - 1);
      await model.setAlert(AlertMode.off);
      await model.setExerciseTimer(false);
      await model.setTimerLockScreen(false);
      await model.setTimerStatusBar(false);
      await model.setHold(
        model.hold.copyWith(buttonPerSecond: 2, buttonColor: '#112233'),
      );
      await model.agreeToLiability();
      await model.signOut();

      final again = AppModel(store: PrefsMendingStore(), catalog: testCatalog);
      await again.load();
      expect(again.use24Hour, isFalse);
      expect(again.darkMode, isTrue);
      expect(again.weightUnit, WeightUnit.kg);
      expect(again.idleTimeout, isFalse);
      expect(again.textSize, textSizeScales.length - 1);
      expect(again.tabIconSize, tabIconScales.length - 1);
      expect(again.alert, AlertMode.off);
      expect(again.exerciseTimer, isFalse);
      expect(again.timerLockScreen, isFalse);
      expect(again.timerStatusBar, isFalse);
      expect(again.signedIn, isFalse);
      expect(again.liabilityAgreed, isTrue);
      expect(again.hold.buttonPerSecond, 2);
      expect(again.hold.buttonColor, '#112233');
      expect(again.hold.backgroundPerSecond, 0);
    },
  );

  testWidgets('the menu switches theme and time, exports, and logs out', (
    tester,
  ) async {
    String? shared;
    final previous = shareExport;
    shareExport = (json) {
      shared = json;
      return Future<void>.value();
    };
    addTearDown(() => shareExport = previous);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final model = AppModel(
      store: MemoryMendingStore(
        StoreData(
          initialized: true,
          exercises: const [
            MyExercise(
              user: melissaProfileId,
              movementId: 'arch-roll',
              setsOverride: 3,
              repsOverride: 12,
              frequencyOverride: 2,
              starred: true,
            ),
          ],
          completions: [
            Completion(
              user: melissaProfileId,
              movementId: 'arch-roll',
              completedAt: DateTime(2026, 11, 1, 8),
              sets: 1,
              reps: 10,
            ),
            Completion(
              user: melissaProfileId,
              movementId: 'arch-roll',
              completedAt: DateTime(2026, 11, 2, 18, 30),
              sets: 1,
              reps: 8,
            ),
          ],
          reviews: const [],
          skippedReviewSession: null,
        ),
      ),
      catalog: testCatalog,
      now: () => DateTime(2026, 11, 2, 20),
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();

    final menu = tester.getRect(find.byKey(const Key('app-menu')));
    final search = tester.getRect(find.byKey(const Key('home-search')));
    expect(menu.right, closeTo(search.right, 1));

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Melissa'), findsOneWidget);
    expect(find.text('24-hour time'), findsOneWidget);
    expect(find.text('Idle timeout'), findsOneWidget);
    expect(find.text('Dark mode'), findsOneWidget);
    expect(find.text('Weight unit'), findsOneWidget);
    expect(find.text('Hold alert'), findsOneWidget);
    expect(find.text('Colors'), findsOneWidget);
    final animations = tester.getRect(find.byKey(const Key('menu-animations')));
    final unit = tester.getRect(find.byKey(const Key('weight-unit')));
    final dark = tester.getRect(find.byKey(const Key('dark-mode')));
    expect(animations.bottom, lessThanOrEqualTo(unit.top + 1));
    expect(unit.bottom, lessThanOrEqualTo(dark.top + 1));
    expect(model.alert, AlertMode.vibrate);
    expect(find.byKey(const Key('menu-notifications')), findsOneWidget);
    expect(find.byKey(const Key('menu-alert-sound')), findsNothing);

    await tester.tap(find.byKey(const Key('vibrate')));
    await tester.pumpAndSettle();
    expect(model.alert, AlertMode.sound);
    expect(find.text('Vibrate and sound'), findsOneWidget);
    expect(find.byKey(const Key('vibrate')), findsOneWidget);

    await tester.tap(find.byKey(const Key('weight-unit')));
    await tester.pumpAndSettle();
    expect(model.weightUnit, WeightUnit.kg);
    expect(find.text('kg'), findsOneWidget);

    await tester.tap(find.byKey(const Key('use-24-hour')));
    await tester.pumpAndSettle();
    expect(model.use24Hour, isFalse);
    expect(
      MediaQuery.alwaysUse24HourFormatOf(tester.element(find.byType(HomePage))),
      isFalse,
    );
    expect(find.byKey(const Key('use-24-hour')), findsOneWidget);

    expect(model.idleTimeout, isTrue);
    await tester.ensureVisible(find.byKey(const Key('idle-timeout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('idle-timeout')));
    await tester.pumpAndSettle();
    expect(model.idleTimeout, isFalse);
    expect(find.byKey(const Key('idle-timeout')), findsOneWidget);

    await tester.tap(find.byKey(const Key('dark-mode')));
    await tester.pumpAndSettle();
    final colors = MendingColors.of(tester.element(find.byType(HomePage)));
    expect(colors.paper, paletteDarkPaper);
    expect(colors.ink, paletteDarkInk);
    expect(colors.blue, paletteDarkBlue);
    expect(colors.nav, paletteDarkNav);
    expect(colors.figureFill, paletteWhite);
    expect(find.byKey(const Key('dark-mode')), findsOneWidget);
    expect(find.text('Text size'), findsOneWidget);
    String sizeLabel() =>
        tester.widget<Text>(find.byKey(const Key('text-size-label'))).data!;
    expect(sizeLabel(), 'Default');
    await tester.ensureVisible(find.byKey(const Key('text-size-larger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('text-size-larger')));
    await tester.pumpAndSettle();
    expect(model.textSize, 2);
    expect(sizeLabel(), 'Large');
    expect(
      MediaQuery.textScalerOf(tester.element(find.byType(HomePage))).scale(20),
      24,
    );
    await tester.tap(find.byKey(const Key('text-size-smaller')));
    await tester.pumpAndSettle();
    expect(sizeLabel(), 'Default');
    expect(find.text('Tab icons'), findsNothing);

    await tester.tap(find.byKey(const Key('menu-notifications')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('timer-unavailable')), findsOneWidget);
    expect(find.byKey(const Key('exercise-timer')), findsNothing);
    expect(find.text('Alert sound'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('notifications-alert-sound'))).dy,
      lessThan(tester.getTopLeft(find.text('During a workout')).dy),
    );
    final during = tester.widget<Text>(find.text('During a workout'));
    final reminders = tester.widget<Text>(find.text('Reminders'));
    expect(during.style?.fontSize, reminders.style?.fontSize);
    expect(during.style?.fontWeight, reminders.style?.fontWeight);
    expect(find.text('During a workout'), findsOneWidget);
    expect(find.text('Reminders'), findsOneWidget);
    expect(find.text('Send reminders to help your MiMi move'), findsOneWidget);
    expect(find.text('Schedule'), findsOneWidget);
    expect(find.text('message'), findsOneWidget);
    expect(find.text('Default'), findsNWidgets(2));
    expect(find.text('Custom'), findsOneWidget);
    expect(find.text('Reminder 1'), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('reminder-message')))
          .controller
          ?.text,
      'Train your MiMi?',
    );
    await tester.ensureVisible(find.byKey(const Key('reminder-custom')));
    await tester.tap(find.byKey(const Key('reminder-custom')));
    await tester.pumpAndSettle();
    expect(find.text('Reminder 1'), findsNothing);
    expect(find.text('ON'), findsOneWidget);
    expect(find.byKey(const Key('reminder-remove-everyday')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('add-reminder')));
    await tester.tap(find.byKey(const Key('add-reminder')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reminder-divider-1')), findsOneWidget);
    expect(find.byTooltip('Remove reminder'), findsNWidgets(2));
    await tester.ensureVisible(find.byKey(const Key('reminder-enabled')));
    await tester.tap(find.byKey(const Key('reminder-enabled')));
    await tester.pumpAndSettle();
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('Custom'), findsNothing);
    expect(find.text('Schedule'), findsNothing);
    expect(find.byKey(const Key('reminder-message')), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-profile')));
    await tester.pumpAndSettle();
    expect(find.text('Days logged'), findsOneWidget);
    expect(find.byKey(const Key('days-logged')), findsOneWidget);
    expect(find.text('2 days'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-advanced')));
    await tester.tap(find.byKey(const Key('menu-advanced')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-export')));
    await tester.tap(find.byKey(const Key('menu-export')));
    await tester.pumpAndSettle();
    expect(shared, contains('"setsOverride": 3'));
    expect(shared, contains('"frequencyOverride": 2'));
    expect(shared, contains('"movementId": "arch-roll"'));
    expect(shared, contains('"buttonPerSecond": 0.25'));
    expect(shared, contains('"backgroundColor": "#145C38"'));
    expect(shared, contains('"textColor": "#0E3B24"'));
    expect(shared, contains('"textFlashColor": "#141820"'));
    expect(find.byKey(const Key('menu-export')), findsNothing);

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-log-out')));
    await tester.tap(find.byKey(const Key('menu-log-out')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-melissa')), findsOneWidget);
    expect(find.text('Melissa'), findsOneWidget);

    await tester.tap(find.byKey(const Key('login-melissa')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('app-menu')), findsOneWidget);
    expect(find.byKey(const Key('login-melissa')), findsNothing);
  });

  testWidgets('animations apply a speed and a color, and cancel drops them', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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

    Future<void> openAnimations() async {
      await tester.tap(find.byKey(const Key('app-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-animations')));
      await tester.pumpAndSettle();
    }

    await openAnimations();
    expect(find.widgetWithText(AppBar, 'Colors'), findsOneWidget);
    expect(find.text('Animations'), findsOneWidget);
    expect(find.text('color 1'), findsWidgets);
    expect(find.text('color 2'), findsWidgets);
    expect(find.text('text 1'), findsOneWidget);
    expect(find.text('text 2'), findsOneWidget);
    expect(find.text('#148F4A'), findsWidgets);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('button-speed')))
          .controller!
          .text,
      '0.25',
    );
    expect(model.hold.buttonPerSecond, 0.25);

    Color buttonFill() {
      return tester
          .widget<ColoredBox>(find.byKey(const Key('button-color-fill')))
          .color;
    }

    final resting = buttonFill();
    await tester.enterText(find.byKey(const Key('button-speed')), '0.3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(
      tester
          .widget<Slider>(find.byKey(const Key('button-speed-line')))
          .onChanged,
      isNull,
    );

    await tester.tap(find.byKey(const Key('button-preset-1')));
    await tester.pump();
    expect(
      tester
          .widget<Slider>(find.byKey(const Key('button-speed-line')))
          .onChanged,
      isNotNull,
    );

    await tester.tap(find.byKey(const Key('animation-play')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(buttonFill(), isNot(resting));
    await tester.tap(find.byKey(const Key('animation-play')));
    await tester.pump();
    expect(buttonFill(), resting);

    await tester.tap(find.byKey(const Key('button-color-fill')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('color-hex')))
          .controller!
          .text,
      '#148F4A',
    );
    await tester.enterText(find.byKey(const Key('color-hex')), '#0f0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.tap(find.byKey(const Key('color-cancel')));
    await tester.pumpAndSettle();
    expect(buttonFill(), resting);
    expect(model.hold.buttonColor, isNull);

    await tester.tap(find.byKey(const Key('button-color-fill')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('color-hex')), '#0f0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.tap(find.byKey(const Key('color-revert')));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('color-hex')))
          .controller!
          .text,
      '#148F4A',
    );
    await tester.enterText(find.byKey(const Key('color-hex')), '#0f0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.tap(find.byKey(const Key('color-apply')));
    await tester.pumpAndSettle();
    expect(buttonFill(), const Color(0xFF00FF00));
    expect(model.hold.buttonColor, isNull);

    await tester.tap(find.byKey(const Key('button-preset-4')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('animation-apply')));
    await tester.pumpAndSettle();
    expect(model.hold.buttonPerSecond, 2);
    expect(model.hold.buttonColor, '#00FF00');
    expect(find.byKey(const Key('app-menu')), findsOneWidget);

    await openAnimations();
    await tester.dragUntilVisible(
      find.text('Other colors'),
      find.byKey(const Key('colors-list')),
      const Offset(0, -300),
    );
    expect(find.text('Other colors'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('#163A7A'),
      find.byKey(const Key('colors-list')),
      const Offset(0, -300),
    );
    expect(find.text('#163A7A'), findsWidgets);
  });

  testWidgets('alert sound lists the phone default', (tester) async {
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
    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-notifications')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notifications-alert-sound')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Alert sound'), findsOneWidget);
    expect(find.byKey(const Key('alert-sound-default')), findsOneWidget);
    await tester.tap(find.byKey(const Key('alert-sound-default')));
    await tester.pump();
    expect(model.alertSound, isEmpty);
    expect(model.alertSoundTitle, 'Default');
  });

  test('a save without profiles keeps Melissa', () {
    final data = StoreData.fromJson({
      'schemaVersion': 4,
      'initialized': true,
      'exercises': [],
      'completions': [],
      'reviews': [],
    });
    expect(data.profiles.single.id, melissaProfileId);
    expect(data.profiles.single.name, 'Melissa');
    expect(data.activeProfileId, melissaProfileId);
    final routine = Routine.fromJson({'id': 'old', 'name': 'Old', 'slots': []});
    expect(routine.profileId, melissaProfileId);
  });

  testWidgets('a second profile keeps its own starters', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final model = AppModel(
      store: MemoryMendingStore(
        StoreData(
          initialized: true,
          exercises: const [],
          completions: [
            Completion(
              user: melissaProfileId,
              movementId: 'arch-roll',
              completedAt: DateTime(2026, 11, 2, 8),
              sets: 1,
              reps: 10,
            ),
          ],
          reviews: const [],
          skippedReviewSession: null,
          routines: const [
            Routine(
              id: 'morning',
              name: 'Morning',
              profileId: melissaProfileId,
            ),
          ],
        ),
      ),
      catalog: testCatalog,
      now: () => DateTime(2026, 11, 2, 20),
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    final profile = tester.getRect(find.byKey(const Key('menu-profile')));
    final logout = tester.getRect(find.byKey(const Key('menu-log-out')));
    final textSize = tester.getRect(find.text('Text size'));
    expect(profile.bottom, lessThanOrEqualTo(logout.top + 1));
    expect(logout.bottom, lessThanOrEqualTo(textSize.top + 1));

    await tester.tap(find.byKey(const Key('menu-profile')));
    await tester.pumpAndSettle();
    expect(
      find.text('Profiles are only saved on this phone for now.'),
      findsOneWidget,
    );
    expect(find.text('1 day'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new-profile')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('profile-name')), 'Sam');
    await tester.pump();
    await tester.tap(find.byKey(const Key('starter-hip')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('starter-abs')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('save-profile')));
    await tester.tap(find.byKey(const Key('save-profile')));
    await tester.pumpAndSettle();

    expect(find.text('0 days'), findsOneWidget);
    expect(model.activeProfile.name, 'Sam');
    expect(model.daysLogged(), 0);
    expect(model.routines.map((routine) => routine.name), contains('Morning'));
    final hip = model.ownRoutines.firstWhere(
      (routine) => routine.name == 'Hip circuit',
    );
    final abs = model.ownRoutines.firstWhere(
      (routine) => routine.name == 'Abs of steel',
    );
    expect(model.ownRoutines, hasLength(2));
    expect(hip.sets, 1);
    expect(hip.slots, hasLength(8));
    expect(hip.slots.map((slot) => slot.movementId), [
      ...hipCircuitMovementIds,
      ...hipCircuitMovementIds,
    ]);
    expect(
      hip.slots.take(4).every((slot) => slot.side == SlotSide.right),
      isTrue,
    );
    expect(
      hip.slots.skip(4).every((slot) => slot.side == SlotSide.left),
      isTrue,
    );
    final absIds = abs.slots.map((slot) => slot.movementId).toList();
    expect(abs.sets, 1);
    expect(absIds, absOfSteelMovementIds);
    for (final slot in [...hip.slots, ...abs.slots]) {
      expect(slot.count, 30);
      expect(slot.timed, isTrue);
      expect(slot.isRest, isFalse);
    }
    expect(abs.slots.every((slot) => slot.side == null), isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Morning'), findsNothing);
    expect(find.text('Hip circuit'), findsOneWidget);
    expect(find.text('Abs of steel'), findsOneWidget);

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-$melissaProfileId')));
    await tester.pumpAndSettle();
    expect(find.text('1 day'), findsOneWidget);
    expect(model.ownRoutines.single.name, 'Morning');
    expect(model.daysLogged(), 1);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Morning'), findsOneWidget);
    expect(find.text('Hip circuit'), findsNothing);
    expect(find.text('Abs of steel'), findsNothing);

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-log-out')));
    await tester.pumpAndSettle();
    expect(find.text('Melissa'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
    expect(find.byKey(const Key('login-melissa')), findsOneWidget);
    final sam = model.profiles.firstWhere((profile) => profile.name == 'Sam');
    expect(find.byKey(Key('login-${sam.id}')), findsOneWidget);
  });
}
