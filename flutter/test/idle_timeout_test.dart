import 'package:flutter_test/flutter_test.dart';
import 'package:mending/domain/idle_timeout.dart';

void main() {
  test('a short step asks after 20 minutes', () {
    expect(
      idlePromptAt(targetSeconds: 30, idleFrom: Duration.zero),
      idleShortLimit,
    );
    expect(
      idlePromptAt(targetSeconds: 0, idleFrom: Duration.zero),
      idleShortLimit,
    );
    expect(
      idleTargetSeconds(
        resting: false,
        timed: false,
        restSeconds: 0,
        target: 12,
      ),
      0,
    );
  });

  test('a hold or rest of 10 minutes asks 60 minutes past the target', () {
    expect(idleUsesLongTarget(10 * 60), isTrue);
    expect(
      idlePromptAt(targetSeconds: 15 * 60, idleFrom: Duration.zero),
      const Duration(minutes: 75),
    );
    expect(
      idleTargetSeconds(
        resting: true,
        timed: false,
        restSeconds: 10 * 60,
        target: 0,
      ),
      10 * 60,
    );
    expect(
      idlePromptAt(targetSeconds: 10 * 60, idleFrom: Duration.zero),
      const Duration(minutes: 70),
    );
  });

  test('still exercising waits another 20 minutes, or 60 on a long target', () {
    expect(
      idlePromptAt(targetSeconds: 30, idleFrom: const Duration(minutes: 20)),
      const Duration(minutes: 40),
    );
    expect(
      idlePromptAt(
        targetSeconds: 15 * 60,
        idleFrom: const Duration(minutes: 75),
      ),
      const Duration(minutes: 135),
    );
  });

  test('the countdown runs from 60 to 0', () {
    expect(idleCountdownLeft(Duration.zero), 60);
    expect(idleCountdownLeft(const Duration(seconds: 1)), 59);
    expect(idleCountdownLeft(const Duration(seconds: 60)), 0);
    expect(idleCountdownLeft(const Duration(seconds: 90)), 0);
  });
}
