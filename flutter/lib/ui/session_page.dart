import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../data/exercise_timer.dart';
import '../domain/effective.dart';
import '../domain/exercise_timer.dart';
import '../domain/hold_look.dart';
import '../domain/movement_type.dart';
import '../domain/my_exercise.dart';
import '../domain/routine.dart';
import '../state/mending_scope.dart';
import 'body_area_icon.dart';
import 'buzz.dart';
import 'celebration_page.dart';
import 'movement_visual_view.dart';
import 'theme.dart';

/// Route name for a guided exercise. The tab bar hides while this is on top.
const sessionRouteName = 'session';

/// A finished exercise inside a routine. The page pops this instead of a
/// celebration. Cancelling pops nothing.
class SessionStepResult {
  const SessionStepResult({
    required this.movementId,
    required this.movementName,
    required this.setReps,
  });

  final String movementId;
  final String movementName;
  final List<int> setReps;
}

/// One exercise or rest in a run. [reps] is the count to log. A rest has no
/// movement.
class SessionPlanStep {
  const SessionPlanStep.exercise({
    required this.movement,
    required this.reps,
    required this.timed,
    required this.setNumber,
    required this.setCount,
    this.round = 0,
    this.roundCount = 1,
    this.side,
  }) : restSeconds = 0;

  const SessionPlanStep.rest(
    this.restSeconds, {
    this.round = 0,
    this.roundCount = 1,
  }) : movement = null,
       reps = 0,
       timed = false,
       setNumber = 1,
       setCount = 1,
       side = null;

  final MovementType? movement;
  final int reps;
  final bool timed;
  final int restSeconds;
  final int setNumber;
  final int setCount;

  /// Which time through a routine this step belongs to, starting at 0.
  final int round;
  final int roundCount;

  /// "Left side" or "Right side" when this page is one side of a slot.
  final String? side;

  bool get isRest => movement == null;
}

/// Sets of one exercise, with a rest between them when [restSeconds] is above
/// 0.
List<SessionPlanStep> exerciseSteps({
  required MovementType movement,
  required int sets,
  required int reps,
  required int restSeconds,
  required bool timed,
}) {
  final steps = <SessionPlanStep>[];
  for (var set = 1; set <= sets; set++) {
    if (set > 1 && restSeconds > 0) {
      steps.add(SessionPlanStep.rest(restSeconds));
    }
    steps.add(
      SessionPlanStep.exercise(
        movement: movement,
        reps: reps,
        timed: timed,
        setNumber: set,
        setCount: sets,
      ),
    );
  }
  return steps;
}

/// Page labels for one slot. A null entry is a page with no side.
List<String?> slotPages(MovementType movement, SlotSide? side) {
  if (!movement.sided) return const [null];
  return switch (side ?? SlotSide.both) {
    SlotSide.both => const ['Left side', 'Right side'],
    SlotSide.left => const ['Left side'],
    SlotSide.right => const ['Right side'],
  };
}

/// Walks a routine. A sided slot on both is a left page, then a right page,
/// with no rest between them. Each page uses that slot's count.
List<SessionPlanStep> routinePlaySteps({
  required List<RoutineSlot> slots,
  required int rounds,
  required MovementType? Function(String id) movementFor,
  required MyExercise? Function(MovementType movement) exerciseFor,
}) {
  final steps = <SessionPlanStep>[];
  final count = rounds < 1 ? 1 : rounds;
  for (var round = 0; round < count; round++) {
    for (final slot in slots) {
      if (slot.isRest) {
        steps.add(
          SessionPlanStep.rest(
            slot.restSeconds,
            round: round,
            roundCount: count,
          ),
        );
        continue;
      }
      final movement = movementFor(slot.movementId!);
      if (movement == null) continue;
      final exercise = exerciseFor(movement);
      final timed = effectiveTimed(movement, exercise);
      final raw = slot.count ?? effectiveReps(movement, exercise);
      final reps = timed
          ? raw.clamp(minHoldSeconds, maxHoldSeconds)
          : raw.clamp(1, maxReps);
      for (final side in slotPages(movement, slot.side)) {
        steps.add(
          SessionPlanStep.exercise(
            movement: movement,
            reps: reps,
            timed: timed,
            setNumber: 1,
            setCount: 1,
            round: round,
            roundCount: count,
            side: side,
          ),
        );
      }
    }
  }
  return steps;
}

/// Walks exercise and rest steps. Previous and Next keep each step's clock.
/// Leaving can save the steps already reached, or log nothing.
class SessionPage extends StatefulWidget {
  SessionPage({
    super.key,
    required MovementType movement,
    required int sets,
    required int reps,
    required int restSeconds,
    required bool timed,
  }) : routineRun = false,
       routineName = '',
       steps = exerciseSteps(
         movement: movement,
         sets: sets,
         reps: reps,
         restSeconds: restSeconds,
         timed: timed,
       );

  const SessionPage.routine({
    super.key,
    required this.steps,
    required this.routineName,
  }) : routineRun = true;

  final bool routineRun;
  final String routineName;
  final List<SessionPlanStep> steps;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _LiveStep {
  _LiveStep.fromPlan(SessionPlanStep plan)
    : movement = plan.movement,
      reps = plan.reps,
      target = plan.reps,
      timed = plan.timed,
      restSeconds = plan.restSeconds,
      setNumber = plan.setNumber,
      setCount = plan.setCount,
      round = plan.round,
      roundCount = plan.roundCount,
      side = plan.side;

  final MovementType? movement;
  int reps;
  final int target;
  final bool timed;
  int restSeconds;
  final int setNumber;
  final int setCount;
  final int round;
  final int roundCount;
  final String? side;
  Duration elapsed = Duration.zero;
  DateTime? runningSince;
  var buzzed = false;

  bool get isRest => movement == null;
}

class _SessionPageState extends State<SessionPage>
    with SingleTickerProviderStateMixin {
  late final List<_LiveStep> _steps = [
    for (final step in widget.steps) _LiveStep.fromPlan(step),
  ];
  var _index = 0;
  Ticker? _ticker;
  var _finishing = false;

  _LiveStep get _step => _steps[_index];

  bool get _resting => _step.isRest;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      if (!mounted) return;
      _watchHold();
      setState(() {});
    })..start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _resume(_index);
      _pushTimer();
    });
  }

  @override
  void dispose() {
    _ticker?.dispose();
    unawaited(showExerciseTimer(null));
    super.dispose();
  }

  void _pushTimer() {
    if (!mounted || _steps.isEmpty) return;
    final model = MendingScope.of(context);
    final step = _step;
    final startedAt = _now().subtract(_elapsedOf(step));
    final request = phoneTimer(
      enabled: model.exerciseTimer,
      name: _timerName(step),
      resting: step.isRest,
      timed: step.timed,
      seconds: step.isRest ? step.restSeconds : step.reps,
      setStartedAt: step.isRest ? null : startedAt,
      restStartedAt: step.isRest ? startedAt : null,
      restEndsAt: step.isRest
          ? startedAt.add(Duration(seconds: step.restSeconds))
          : null,
      lockScreen: model.timerLockScreen,
      statusBar: model.timerStatusBar,
    );
    unawaited(
      showExerciseTimer(request).then((denied) {
        if (denied && mounted) model.setExerciseTimer(false);
      }),
    );
  }

  DateTime _now() => MendingScope.of(context).now();

  String _workName(_LiveStep step) {
    final side = step.side;
    if (side == null) return step.movement!.name;
    return '${step.movement!.name}, ${side.toLowerCase()}';
  }

  String _timerName(_LiveStep step) {
    if (!step.isRest) return _workName(step);
    for (var i = _index - 1; i >= 0; i--) {
      final earlier = _steps[i];
      if (!earlier.isRest) return _workName(earlier);
    }
    for (final other in _steps) {
      if (!other.isRest) return _workName(other);
    }
    return 'Rest';
  }

  void _pause(int index) {
    final step = _steps[index];
    final since = step.runningSince;
    if (since == null) return;
    final delta = _now().difference(since);
    if (!delta.isNegative) step.elapsed += delta;
    step.runningSince = null;
  }

  void _resume(int index) {
    _steps[index].runningSince ??= _now();
  }

  Duration _elapsedOf(_LiveStep step) {
    final since = step.runningSince;
    if (since == null) return step.elapsed;
    final extra = _now().difference(since);
    if (extra.isNegative) return step.elapsed;
    return step.elapsed + extra;
  }

  /// Exercise steps from the start through [through], skipping a count of 0.
  List<_LiveStep> _logged({required int through}) {
    final last = through.clamp(0, _steps.length - 1);
    return [
      for (var i = 0; i <= last; i++)
        if (!_steps[i].isRest && _steps[i].reps > 0) _steps[i],
    ];
  }

  Future<void> _onNext() async {
    if (_finishing || _steps.isEmpty) return;
    _pause(_index);
    final step = _step;
    final last = _index >= _steps.length - 1;
    if (last || (!step.isRest && step.reps <= 0)) {
      await _finish(_logged(through: _index));
      return;
    }
    setState(() {
      _index++;
      _resume(_index);
    });
    _pushTimer();
  }

  void _onPrevious() {
    if (_finishing || _index == 0) return;
    _pause(_index);
    setState(() {
      _index--;
      _resume(_index);
    });
    _pushTimer();
  }

  void _addRest() {
    setState(() => _step.restSeconds += 30);
    _pushTimer();
  }

  int get _countStep => _step.timed ? holdStepSeconds : 1;

  int get _countMax => _step.timed ? maxHoldSeconds : maxReps;

  /// The prescribed hold has elapsed, so this round can move on.
  bool get _holdFinished {
    final step = _step;
    if (step.isRest || !step.timed || step.target <= 0) return false;
    return _elapsedOf(step) >= Duration(seconds: step.target);
  }

  /// Buzz once when a hold finishes, if vibration is on.
  void _watchHold() {
    final step = _step;
    if (step.isRest || !step.timed || step.target <= 0) return;
    final finished = _elapsedOf(step) >= Duration(seconds: step.target);
    if (!finished || step.buzzed) return;
    step.buzzed = true;
    if (!MendingScope.of(context).vibrate) return;
    buzzPhone();
  }

  Future<void> _finish(List<_LiveStep> logged) async {
    if (_finishing) return;
    _finishing = true;
    _ticker?.stop();
    if (logged.isEmpty) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final model = MendingScope.of(context);
    if (widget.routineRun) {
      for (final step in logged) {
        await model.complete(
          movementId: step.movement!.id,
          sets: 1,
          reps: step.reps,
          setReps: [step.reps],
        );
      }
    } else {
      final reps = [for (final step in logged) step.reps];
      await model.complete(
        movementId: logged.first.movement!.id,
        sets: reps.length,
        reps: reps.first,
        setReps: reps,
      );
    }
    if (!mounted) return;
    final last = logged.last;
    if (widget.routineRun) {
      Navigator.of(context).pop(
        SessionStepResult(
          movementId: last.movement!.id,
          movementName: last.movement!.name,
          setReps: [last.reps],
        ),
      );
      return;
    }
    await Navigator.of(context).pushReplacement(
      celebrationRoute(
        movementId: last.movement!.id,
        movementName: last.movement!.name,
        setReps: [for (final step in logged) step.reps],
      ),
    );
  }

  Future<void> _confirmLeave() async {
    final saving = _logged(through: _index);
    final choice = await showDialog<_Leave>(
      context: context,
      builder: (context) => _EndExerciseDialog(canSave: saving.isNotEmpty),
    );
    if (!mounted || choice == null || choice == _Leave.stay) return;
    if (choice == _Leave.end) {
      _ticker?.stop();
      Navigator.of(context).pop();
      return;
    }
    await _finish(saving);
  }

  HoldLook get _look => MendingScope.of(context).look;

  HoldSettings get _hold => MendingScope.of(context).hold;

  Color? _wash(BuildContext _, bool holdFinished) {
    if (!holdFinished) return null;
    final look = _look;
    return Color.lerp(
      look.background,
      look.backgroundFlash,
      holdWave(_elapsedOf(_step), _hold.backgroundPerSecond),
    );
  }

  Color? _doneColor(BuildContext _, bool holdFinished) {
    if (!holdFinished) return null;
    final look = _look;
    return Color.lerp(
      look.button,
      look.buttonFlash,
      holdWave(_elapsedOf(_step), _hold.buttonPerSecond),
    );
  }

  Color? _doneForeground(bool holdFinished) {
    if (!holdFinished) return null;
    final look = _look;
    return Color.lerp(
      look.text,
      look.textFlash,
      holdWave(_elapsedOf(_step), _hold.buttonPerSecond),
    );
  }

  String get _title => widget.routineRun ? widget.routineName : '';

  @override
  Widget build(BuildContext context) {
    final holdFinished = _holdFinished;
    final wash = _wash(context, holdFinished);
    final next = FilledButton(
      key: const Key('session-next'),
      onPressed: _onNext,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 56),
        backgroundColor: _doneColor(context, holdFinished),
        foregroundColor: _doneForeground(holdFinished),
        textStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ).copyWith(enableFeedback: false),
      child: const Text('Next'),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmLeave();
      },
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: wash,
            appBar: AppBar(backgroundColor: wash, title: Text(_title)),
            body: _resting ? _restView() : _setView(context),
            bottomNavigationBar: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scrolls =
                      widget.routineRun &&
                      _roundMarksOverflow(constraints.maxWidth - 40);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.routineRun) ...[
                          _setDots(),
                          const SizedBox(height: 8),
                          _roundMarks(),
                          SizedBox(height: scrolls ? 24 : 12),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: _index == 0
                                  ? const SizedBox.shrink()
                                  : OutlinedButton(
                                      key: const Key('session-previous'),
                                      onPressed: _onPrevious,
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(56),
                                      ).copyWith(enableFeedback: false),
                                      child: const Text('Previous'),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: next),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (holdFinished)
            const Positioned.fill(
              child: IgnorePointer(child: _EdgeChecks(key: Key('set-ready'))),
            ),
        ],
      ),
    );
  }

  /// The exercise name, with a circuit step under it. "Set n of m" stays when
  /// this exercise has more than one set and no step name.
  Widget _setHeading(_LiveStep current) {
    final movement = current.movement!;
    final set = current.setNumber;
    final step = movement.stepForSet(set);
    final side = current.side ?? movement.sideForSet(set);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                movement.name,
                style: TextStyle(
                  color: context.mending.ink,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (step != null) ...[
                const SizedBox(height: 4),
                Text(
                  step.name,
                  style: TextStyle(
                    color: context.mending.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ] else if (current.setCount > 1) ...[
                const SizedBox(height: 4),
                Text(
                  'Set $set of ${current.setCount}',
                  style: TextStyle(
                    color: context.mending.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (side != null) ...[
                const SizedBox(height: 4),
                Text(
                  side,
                  style: TextStyle(
                    color: context.mending.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (step != null && step.cue.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  step.cue,
                  style: TextStyle(
                    color: context.mending.ink,
                    height: 1.4,
                    fontSize: 16,
                  ),
                ),
              ],
            ],
          ),
        ),
        const _VibrateButton(),
      ],
    );
  }

  Widget _restHeading() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            'Rest',
            style: TextStyle(
              color: context.mending.ink,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const _VibrateButton(),
      ],
    );
  }

  String _nextLabel() {
    if (_index + 1 >= _steps.length) return '';
    final next = _steps[_index + 1];
    if (next.isRest) return 'Next: rest';
    if (next.side != null) {
      return 'Next: ${next.movement!.name}, ${next.side!.toLowerCase()}';
    }
    final move = next.movement!.stepForSet(next.setNumber);
    if (move == null) return 'Next: set ${next.setNumber} of ${next.setCount}';
    final side = next.movement!.sideForSet(next.setNumber);
    if (side == null) return 'Next: ${move.name}';
    return 'Next: ${move.name}, ${side.toLowerCase()}';
  }

  Widget _setView(BuildContext context) {
    final model = MendingScope.of(context);
    final step = _step;
    final movement = step.movement!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        _setHeading(step),
        const SizedBox(height: 12),
        MovementVisualView(visual: model.catalog.visualFor(movement.id)),
        const SizedBox(height: 16),
        Text(
          _clock(_elapsedOf(step).inSeconds),
          key: const Key('set-elapsed'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.mending.ink,
            fontSize: 40,
            fontWeight: FontWeight.w800,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          step.timed
              ? 'Hold ${restLabel(step.target)}'
              : (step.target == 1 ? 'Do 1 rep' : 'Do ${step.target} reps'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.mending.ink,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              key: const Key('session-reps-remove'),
              onPressed: step.reps > 0
                  ? () {
                      setState(
                        () => step.reps = (step.reps - _countStep).clamp(
                          0,
                          _countMax,
                        ),
                      );
                      _pushTimer();
                    }
                  : null,
              icon: const Icon(Icons.remove),
            ),
            Text(
              step.timed ? restLabel(step.reps) : '${step.reps}',
              style: TextStyle(
                color: context.mending.ink,
                fontSize: 40,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            IconButton(
              key: const Key('session-reps-add'),
              onPressed: step.reps < _countMax
                  ? () {
                      setState(
                        () => step.reps = (step.reps + _countStep).clamp(
                          0,
                          _countMax,
                        ),
                      );
                      _pushTimer();
                    }
                  : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }

  Widget _restView() {
    final step = _step;
    final elapsed = _elapsedOf(step);
    final progress = step.restSeconds == 0
        ? 0.0
        : elapsed.inMilliseconds / (step.restSeconds * 1000);
    final coming = _nextLabel();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        _restHeading(),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final span = constraints.maxWidth;
            final diameter = span < 600
                ? span * 0.55
                : (span * 0.28).clamp(180.0, 260.0);
            return Center(
              child: SizedBox(
                width: diameter,
                height: diameter,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      strokeWidth: 10,
                      color: context.mending.blue,
                      backgroundColor: context.mending.blue.withValues(
                        alpha: 0.15,
                      ),
                    ),
                    Center(
                      child: Text(
                        _clock(elapsed.inSeconds),
                        key: const Key('rest-elapsed'),
                        style: TextStyle(
                          color: context.mending.ink,
                          fontSize: 52,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 48),
        Center(
          child: FilledButton(
            key: const Key('add-rest'),
            onPressed: _addRest,
            style: FilledButton.styleFrom(
              backgroundColor: context.mending.blue,
              foregroundColor: Colors.white,
              minimumSize: const Size(220, 56),
              textStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            child: const Text('Add 30s'),
          ),
        ),
        if (coming.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            coming,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.mending.ink, fontSize: 18),
          ),
        ],
      ],
    );
  }

  List<int> _indexesInRound(int round) {
    final indexes = <int>[];
    for (var i = 0; i < _steps.length; i++) {
      if (_steps[i].round == round) indexes.add(i);
    }
    return indexes;
  }

  /// The set you are on, and every set before it, is a solid circle.
  double _roundFill(int round) => round <= _step.round ? 1 : 0;

  Widget _setDots() {
    final ink = context.mending.ink;
    final count = _step.roundCount;
    return Row(
      children: [
        Text(
          'Sets',
          style: TextStyle(
            color: ink,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var round = 0; round < count; round++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _SetCircle(fill: _roundFill(round)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  bool _roundMarksOverflow(double maxWidth) {
    final indexes = _indexesInRound(_step.round);
    if (indexes.length < 2) return false;
    const mark = 32.0;
    const gap = 6.0;
    final width = indexes.length * mark + (indexes.length - 1) * gap;
    return width > maxWidth;
  }

  Widget _roundMarks() {
    final indexes = _indexesInRound(_step.round);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var n = 0; n < indexes.length; n++) ...[
            if (n > 0) const SizedBox(width: 6),
            _StepMark(
              step: _steps[indexes[n]],
              place: indexes[n] < _index
                  ? _Mark.done
                  : indexes[n] == _index
                  ? _Mark.current
                  : _Mark.ahead,
            ),
          ],
        ],
      ),
    );
  }
}

enum _Mark { done, current, ahead }

class _StepMark extends StatelessWidget {
  const _StepMark({required this.step, required this.place});

  final _LiveStep step;
  final _Mark place;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    if (step.isRest) {
      final color = switch (place) {
        _Mark.done => ink,
        _Mark.current => context.mending.blue,
        _Mark.ahead => const Color(0xFFB0B6C2),
      };
      return SizedBox(
        width: 32,
        height: 32,
        child: Center(child: Container(width: 2, height: 20, color: color)),
      );
    }
    final icon = BodyAreaIcon(area: step.movement!.area, size: 22);
    final picture = switch (place) {
      _Mark.done => ColorFiltered(
        colorFilter: const ColorFilter.mode(Colors.black, BlendMode.srcIn),
        child: icon,
      ),
      _Mark.ahead => ColorFiltered(
        colorFilter: const ColorFilter.mode(Color(0xFFB0B6C2), BlendMode.srcIn),
        child: icon,
      ),
      _Mark.current => icon,
    };
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: place == _Mark.current
          ? BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: context.mending.blue, width: 2),
            )
          : null,
      child: picture,
    );
  }
}

class _SetCircle extends StatelessWidget {
  const _SetCircle({required this.fill});

  final double fill;

  @override
  Widget build(BuildContext context) {
    final filled = fill >= 1;
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? context.mending.blue : null,
        border: Border.all(color: context.mending.ink, width: 1.5),
      ),
    );
  }
}

String _clock(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final minutes = safe ~/ 60;
  final rest = safe % 60;
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}

enum _Leave { stay, save, end }

class _EndExerciseDialog extends StatelessWidget {
  const _EndExerciseDialog({required this.canSave});

  final bool canSave;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return Dialog(
      backgroundColor: context.mending.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'End exercise?',
              style: TextStyle(
                color: ink,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              canSave
                  ? 'Cancel returns you to this exercise. Save and finish saves what you have done and ends it.'
                  : 'Cancel returns you to this exercise. Nothing is logged yet.',
              style: TextStyle(color: ink, height: 1.4, fontSize: 16),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(_Leave.stay),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                if (canSave) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(_Leave.save),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                      ),
                      child: const FittedBox(child: Text('Save and finish')),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              key: const Key('session-discard'),
              onPressed: () => Navigator.of(context).pop(_Leave.end),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFC43B3B),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Discard'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Megaphone when vibration is on. A slash turns it off for the whole app.
class _VibrateButton extends StatelessWidget {
  const _VibrateButton();

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final on = model.vibrate;
    final ink = context.mending.ink;
    return IconButton(
      key: const Key('session-vibrate'),
      tooltip: on ? 'Vibrate on' : 'Vibrate off',
      onPressed: () => model.setVibrate(!on),
      icon: SizedBox(
        width: 28,
        height: 28,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.campaign_rounded, color: ink, size: 26),
            if (!on)
              Transform.rotate(
                angle: -0.9,
                child: Container(
                  key: const Key('vibrate-off'),
                  width: 2.5,
                  height: 28,
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Small checks along the screen edge once the hold is finished.
class _EdgeChecks extends StatelessWidget {
  const _EdgeChecks({super.key});

  @override
  Widget build(BuildContext context) {
    final color = context.mending.isDark
        ? const Color(0xFF8EE0B0)
        : const Color(0xFF1B7A45);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (width < 32 || height < 32) return const SizedBox.shrink();
        const gap = 36.0;
        const size = 16.0;
        const pad = 4.0;
        final marks = <Widget>[];
        void place(double x, double y) {
          marks.add(
            Positioned(
              left: x,
              top: y,
              child: Icon(Icons.check_rounded, size: size, color: color),
            ),
          );
        }

        for (var x = pad; x <= width - size - pad; x += gap) {
          place(x, pad);
          place(x, height - size - pad);
        }
        for (var y = pad + gap; y <= height - size - pad - gap; y += gap) {
          place(pad, y);
          place(width - size - pad, y);
        }
        return Stack(children: marks);
      },
    );
  }
}
