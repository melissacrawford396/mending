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
      await tester.tap(find.text('Body'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.bySemanticsLabel('Feet').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BodyFigure), findsNothing);
      final row = tester.getRect(find.text('Arch roll'));
      expect(row.top, greaterThanOrEqualTo(0));
      expect(row.bottom, lessThanOrEqualTo(size.height));
      expect(find.byKey(const Key('area-chip-feet')), findsOneWidget);
    });
  }
}
