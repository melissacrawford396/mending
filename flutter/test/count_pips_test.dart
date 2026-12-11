import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mending/ui/count_pips.dart';

void main() {
  test('fives become groups and the rest stay loose', () {
    expect(tallySplit(3), (groups: 0, loose: 3));
    expect(tallySplit(5), (groups: 1, loose: 0));
    expect(tallySplit(7), (groups: 1, loose: 2));
    expect(tallySplit(10), (groups: 2, loose: 0));
    expect(tallySplit(50), (groups: 10, loose: 0));
  });

  testWidgets('50 reps shrink to fit a narrow row', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            child: Align(
              alignment: Alignment.centerLeft,
              child: CountPips(count: 50, shape: PipShape.triangle),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final paint = find.descendant(
      of: find.byType(CountPips),
      matching: find.byType(CustomPaint),
    );
    expect(tester.getSize(paint).width, lessThanOrEqualTo(200));
  });
}
