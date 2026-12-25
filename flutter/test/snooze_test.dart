import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/reminders.dart';
import 'package:mending/main.dart';
import 'package:mending/state/app_model.dart';

import 'test_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppModel> openApp(WidgetTester tester, DateTime now) async {
    final model = AppModel(
      store: MemoryMendingStore(
        StoreData(
          initialized: true,
          exercises: const [],
          completions: const [],
          reviews: const [],
          skippedReviewSession: null,
          liabilityAgreed: true,
        ),
      ),
      catalog: testCatalog,
      now: () => now,
    );
    await model.load();
    await tester.pumpWidget(MendingApp(model: model, showDisclaimer: false));
    await tester.pump();
    return model;
  }

  testWidgets('snooze offers 20 min, 60 min, and a later time today', (
    tester,
  ) async {
    final model = await openApp(tester, DateTime(2026, 12, 11, 15));
    model.setReminderLaunch(reminderLaunchSnooze);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Snooze'), findsOneWidget);
    expect(find.byKey(const Key('snooze-20')), findsOneWidget);
    expect(find.byKey(const Key('snooze-60')), findsOneWidget);
    expect(find.byKey(const Key('snooze-custom')), findsOneWidget);
    expect(find.text('20 min'), findsOneWidget);
    expect(find.text('60 min'), findsOneWidget);
  });

  testWidgets('late evening hides a snooze that would leave today', (
    tester,
  ) async {
    final model = await openApp(tester, DateTime(2026, 12, 11, 23, 50));
    model.setReminderLaunch(reminderLaunchSnooze);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('snooze-20')), findsNothing);
    expect(find.byKey(const Key('snooze-60')), findsNothing);
    expect(find.byKey(const Key('snooze-custom')), findsOneWidget);
  });
}
