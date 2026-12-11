import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/store.dart';
import 'package:mending/main.dart';
import 'package:mending/state/app_model.dart';

import 'test_catalog.dart';

void main() {
  testWidgets('the first open requires I agree', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = MemoryMendingStore();
    final model = AppModel(store: store, catalog: testCatalog);
    await model.load();
    await tester.pumpWidget(MendingApp(model: model));
    await tester.pump();

    expect(find.text('I am not a Doctor.'), findsOneWidget);
    expect(
      find.text(
        'If you get hurt using this app, the developers of the app are not responsible for that.',
      ),
      findsOneWidget,
    );
    expect(find.text('Home'), findsNothing);
    expect(find.byKey(const Key('liability-agree')), findsOneWidget);
    expect(find.byKey(const Key('liability-decline')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('liability-agree'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('liability-decline'))).dy,
      ),
    );

    await tester.tap(find.byKey(const Key('liability-decline')));
    await tester.pumpAndSettle();
    expect(find.text('This will exit the app.'), findsOneWidget);
    expect(find.byKey(const Key('decline-exit')), findsOneWidget);
    await tester.tap(find.byKey(const Key('decline-stay')));
    await tester.pumpAndSettle();
    expect(find.text('This will exit the app.'), findsNothing);
    expect(find.text('I am not a Doctor.'), findsOneWidget);
    expect(model.liabilityAgreed, isFalse);

    await tester.tap(find.byKey(const Key('liability-agree')));
    await tester.pumpAndSettle();
    expect(model.liabilityAgreed, isTrue);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('I agree'), findsNothing);

    await tester.pumpWidget(MendingApp(model: model));
    await tester.pumpAndSettle();
    expect(find.text('I agree'), findsNothing);
    expect(find.text('Home'), findsOneWidget);

    final again = AppModel(store: store, catalog: testCatalog);
    await again.load();
    expect(again.liabilityAgreed, isTrue);

    await tester.tap(find.byKey(const Key('app-menu')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-legal')));
    await tester.tap(find.byKey(const Key('menu-legal')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-disclaimer')));
    await tester.tap(find.byKey(const Key('menu-disclaimer')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('disclaimer-page')), findsOneWidget);
    expect(find.text('I am not a Doctor.'), findsOneWidget);
    expect(
      find.text(
        'If you get hurt using this app, the developers of the app are not responsible for that.',
      ),
      findsOneWidget,
    );
    expect(find.text('I agree'), findsNothing);
    expect(find.text('I decline'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(Switch), findsNothing);
  });
}
