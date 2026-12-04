import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/store.dart';
import 'package:mending/main.dart';
import 'package:mending/state/app_model.dart';
import 'package:mending/ui/body_figure.dart';

import 'test_catalog.dart';

void main() {
  for (final size in const [
    Size(320, 568),
    Size(360, 640),
    Size(390, 844),
    Size(430, 932),
    Size(600, 1000),
    Size(700, 500),
  ]) {
    testWidgets('fits at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final model = AppModel(
        store: MemoryMendingStore(null),
        catalog: testCatalog,
      );
      await model.load();
      await tester.pumpWidget(MendingApp(model: model));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Exercises'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('make-routine')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const Key('add-routine-slot')));
      await tester.pumpAndSettle();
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
      expect(find.byType(BodyFigure), findsOneWidget);
      final figure = tester.getRect(find.byType(BodyFigure));
      expect(figure.top, greaterThanOrEqualTo(0));
      expect(figure.bottom, lessThanOrEqualTo(size.height));
      expect(figure.width, lessThanOrEqualTo(size.width));
    });
  }
}
