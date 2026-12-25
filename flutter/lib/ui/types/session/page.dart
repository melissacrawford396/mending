import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../../domain/alert_mode.dart';
import '../../../domain/effective.dart';
import '../../../domain/exercise_timer.dart';
import '../../../domain/hold_look.dart';
import '../../../domain/idle_timeout.dart';
import '../../../domain/movement_type.dart';
import '../../../domain/routine.dart';
import '../../../domain/session_plan.dart';
import '../../../state/app_model.dart';
import '../../../state/mending_scope.dart';
import '../../alert_mark.dart';
import '../../body_area_icon.dart';
import '../../movement_visual_view.dart';
import '../../outline_controls.dart';
import '../../theme.dart';
import 'configs.dart';

/// Route name for a guided exercise. The tab bar hides while this is on top.
const sessionRouteName = 'session';

/// Walks exercise and rest steps. Previous and Next keep each step's clock.
/// Leaving can save the steps already reached, or log nothing.
class SessionPage extends StatefulWidget {
  const SessionPage.routine({
    super.key,
    required this.steps,
    required this.routineName,
    required this.routineId,
    this.minimized = false,
    this.onMinimize,
    this.onExpand,
    this.onClosed,
    this.onProgress,
  }) : routineRun = true;

  final bool routineRun;
  final String routineName;
  final String? routineId;
  final List<SessionPlanStep> steps;

  /// The run is a small rectangle over the rest of the app.
  final bool minimized;

  /// Shrinks a hosted run. Null when this page is a route.
  final VoidCallback? onMinimize;

  /// Restores a hosted run to full screen.
  final VoidCallback? onExpand;

  /// Ends a hosted run. A route pops instead.
  final ValueChanged<SessionStepResult?>? onClosed;

  /// The current slot changed, so the routine editor can redraw progress.
  final VoidCallback? onProgress;

  @override
  State<SessionPage> createState() => SessionPageState();
}

class _LiveStep {
  _LiveStep.fromPlan(SessionPlanStep plan)
    : movement = plan.movement,
      reps = plan.count,
      target = plan.count,
      timed = plan.timed,
      restSeconds = plan.restSeconds,
      setNumber = plan.setNumber,
      setCount = plan.setCount,
      round = plan.round,
      roundCount = plan.roundCount,
      side = plan.side,
      playedSide = plan.playedSide,
      slotId = plan.slotId,
      weight = plan.weight,
      started = false;

  final MovementType? movement;
  int reps;
  int target;
  final bool timed;
  int restSeconds;
  final int setNumber;
  final int setCount;
  final int round;
  final int roundCount;
  final String? side;
  final SlotSide? playedSide;
  final String? slotId;
  double? weight;
  var started = false;
  Duration elapsed = Duration.zero;
  DateTime? runningSince;
  var buzzed = false;
  var skipped = false;

  /// Elapsed time when this step last confirmed it was still going.
  Duration idleFrom = Duration.zero;

  bool get isRest => movement == null;
}

class SessionPageState extends State<SessionPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final List<_LiveStep> _steps = [
    for (final step in widget.steps) _LiveStep.fromPlan(step),
  ];
  var _index = 0;
  var _visualLarge = false;
  var _titleOpen = false;
  final _visualKey = GlobalKey();
  final _marksScroll = ScrollController();
  final _setMarkKeys = <String, GlobalKey>{};
  final _gapMarkKeys = <int, GlobalKey>{};
  Ticker? _ticker;
  var _finishing = false;
  var _skipping = false;
  var _skipAdvanced = false;
  int? _skipTo;
  var _alertArmed = false;
  var _askingIdle = false;
  var _leaveOpen = false;
  var _pipControls = false;
  Timer? _pipHide;
  var _lifecycle = AppLifecycleState.resumed;
  AlertMode? _alertMode;
  late final AnimationController _skipX;
  late AppModel _devices;

  _LiveStep get _step => _steps[_index];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _devices = MendingScope.of(context);
    final mode = _devices.alert;
    if (_alertMode != null && _alertMode != mode) unawaited(_armAlert());
    _alertMode = mode;
  }

  SessionStepConfig get _stepConfig =>
      _step.isRest ? sessionRestConfig : sessionExerciseConfig;

  bool get _resting => _stepConfig.resting;

  @override
  void initState() {
    super.initState();
    _skipX = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _skipX.addListener(_onSkipTick);
    _skipX.addStatusListener((status) {
      if (status != AnimationStatus.completed || !mounted) return;
      if (!_skipAdvanced) _commitSkip();
      if (!mounted) return;
      setState(() => _skipping = false);
    });
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker((_) {
      if (!mounted) return;
      _watchHold();
      _watchIdle();
      setState(() {});
    })..start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _resume(_index);
      _pushTimer();
      _snapMarksToCurrent();
      widget.onProgress?.call();
    });
  }

  @override
  void dispose() {
    _pipHide?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _skipX.dispose();
    _marksScroll.dispose();
    _ticker?.dispose();
    unawaited(_devices.showTimer(null));
    unawaited(_devices.clearHoldAlert());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    if (state == AppLifecycleState.resumed) {
      unawaited(_onForeground());
    }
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
      _devices.showTimer(request).then((denied) {
        if (denied && mounted) model.setExerciseTimer(false);
      }),
    );
    unawaited(_armAlert());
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
    final step = _steps[index];
    if (!step.started) {
      _applySlot(step);
      step.started = true;
    }
    step.runningSince ??= _now();
  }

  /// Copies the saved slot onto a step that has not started.
  void _applySlot(_LiveStep step) {
    final routineId = widget.routineId;
    final slotId = step.slotId;
    if (routineId == null || slotId == null) return;
    final model = MendingScope.of(context);
    final routine = model.findRoutine(routineId);
    if (routine == null) return;
    RoutineSlot? slot;
    for (final row in routine.slots) {
      if (row.id == slotId) slot = row;
    }
    if (slot == null) return;
    if (step.isRest) {
      step.restSeconds = slot.restSeconds;
      return;
    }
    final movement = step.movement!;
    final exercise = model.findExercise(movement.id);
    final raw = slot.count ?? effectiveReps(movement, exercise);
    final reps = step.timed ? keptRoutineSlotSeconds(raw) : raw.clamp(1, maxReps);
    step.reps = reps;
    step.target = reps;
    step.weight = slot.weight;
  }

  /// Slot for the step on screen, if this run came from a routine.
  String? get currentSlotId => _steps.isEmpty ? null : _step.slotId;

  /// Slots whose every set and round is already behind the current step.
  Set<String> get finishedSlotIds {
    final ids = <String>{
      for (final step in _steps)
        if (step.slotId != null) step.slotId!,
    };
    return {
      for (final id in ids)
        if (_slotFinished(id)) id,
    };
  }

  bool _slotFinished(String id) {
    for (var i = 0; i < _steps.length; i++) {
      if (_steps[i].slotId == id && i >= _index) return false;
    }
    return true;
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
        if (!_steps[i].isRest && !_steps[i].skipped && _steps[i].reps > 0)
          _steps[i],
    ];
  }

  Future<void> _onNext() async {
    if (_finishing || _skipping || _steps.isEmpty) return;
    _pause(_index);
    final step = _step;
    final last = _index >= _steps.length - 1;
    if (last || (!step.isRest && step.reps <= 0)) {
      await _finish(_logged(through: _index));
      return;
    }
    setState(() {
      _visualLarge = false;
      _titleOpen = false;
      _index++;
      _resume(_index);
    });
    _pushTimer();
    _snapMarksToCurrent();
    widget.onProgress?.call();
  }

  void _onPrevious() {
    if (_finishing || _skipping || _index == 0) return;
    _pause(_index);
    setState(() {
      _visualLarge = false;
      _titleOpen = false;
      _index--;
      _resume(_index);
    });
    _pushTimer();
    _snapMarksToCurrent();
    widget.onProgress?.call();
  }

  void _changeRest(int seconds) {
    final next = (_step.restSeconds + seconds).clamp(
      0,
      routineSlotSecondsMax(_step.restSeconds),
    );
    if (next == _step.restSeconds) return;
    setState(() => _step.restSeconds = next);
    _syncTimer();
  }

  void _syncTimer() {
    if (_step.runningSince == null) {
      unawaited(_devices.showTimer(null));
      unawaited(_devices.clearHoldAlert());
      return;
    }
    _pushTimer();
  }

  void _toggleRun() {
    if (_finishing || _skipping) return;
    if (_step.runningSince != null) {
      _pause(_index);
      unawaited(_devices.showTimer(null));
      unawaited(_devices.clearHoldAlert());
    } else {
      _resume(_index);
      _pushTimer();
    }
    setState(() {});
  }

  void _changeCount(int direction) {
    final step = _step;
    final next = (step.reps + direction * _countStep).clamp(0, _countMax);
    if (next == step.reps) return;
    step.reps = next;
    if (step.timed) {
      step.target = next;
      if (_elapsedOf(step) < Duration(seconds: next)) step.buzzed = false;
      final slotId = step.slotId;
      if (slotId != null) {
        for (var i = _index + 1; i < _steps.length; i++) {
          final other = _steps[i];
          if (other.slotId != slotId || !other.timed) continue;
          other.reps = next;
          other.target = next;
        }
        final routineId = widget.routineId;
        if (routineId != null && next >= 1) {
          unawaited(
            MendingScope.of(context).setSlotCount(routineId, slotId, next),
          );
        }
      }
    }
    setState(() {});
    _syncTimer();
    _watchHold();
  }

  void _onSkip() {
    if (_finishing || _skipping || _steps.isEmpty) return;
    _pause(_index);
    unawaited(_devices.showTimer(null));
    unawaited(_devices.clearHoldAlert());
    final step = _step;
    step.skipped = true;
    var next = _index + 1;
    if (!step.isRest && next < _steps.length && _steps[next].isRest) {
      _steps[next].skipped = true;
      next++;
    }
    _skipTo = next >= _steps.length ? null : next;
    _skipAdvanced = false;
    setState(() {
      _visualLarge = false;
      _skipping = true;
    });
    _skipX.forward(from: 0);
  }

  void _onSkipTick() {
    if (!_skipping || _skipAdvanced || _skipX.value < 0.5) return;
    if (_skipTo == null) return;
    _skipAdvanced = true;
    _commitSkip();
  }

  void _commitSkip() {
    if (_skipAdvanced && _skipTo == null) return;
    _skipAdvanced = true;
    final landing = _skipTo;
    if (landing == null) {
      unawaited(_finish(_logged(through: _index)));
      return;
    }
    setState(() {
      _visualLarge = false;
      _titleOpen = false;
      _index = landing;
      _resume(_index);
    });
    _pushTimer();
    _snapMarksToCurrent();
    widget.onProgress?.call();
  }

  int get _countStep => _step.timed ? holdStepSeconds : 1;

  int get _countMax =>
      _step.timed ? routineSlotSecondsMax(_step.reps) : maxReps;

  /// The prescribed hold has elapsed, so this round can move on.
  bool get _holdFinished {
    final step = _step;
    if (step.isRest || !step.timed) return false;
    return _elapsedOf(step) >= Duration(seconds: step.target);
  }

  /// Buzz once when a hold finishes, if vibration is on and the app is open.
  void _watchHold() {
    final step = _step;
    if (step.isRest || !step.timed) return;
    final finished = _elapsedOf(step) >= Duration(seconds: step.target);
    if (!finished || step.buzzed) return;
    if (_lifecycle != AppLifecycleState.resumed) return;
    step.buzzed = true;
    unawaited(_devices.clearHoldAlert());
    final alert = MendingScope.of(context);
    if (!alert.alert.buzzes) return;
    unawaited(_devices.buzz());
    if (alert.alert.playsSound) unawaited(_devices.playSound(alert.alertSound));
  }

  Future<void> _armAlert() async {
    if (!mounted) return;
    final step = _step;
    final model = MendingScope.of(context);
    if (step.isRest ||
        !step.timed ||
        step.runningSince == null ||
        step.buzzed) {
      _alertArmed = false;
      unawaited(_devices.clearHoldAlert());
      return;
    }
    final left = Duration(seconds: step.target) - _elapsedOf(step);
    if (left <= Duration.zero) {
      _alertArmed = false;
      unawaited(_devices.clearHoldAlert());
      return;
    }
    final armed = await _devices.armHoldAlert(
      endsAt: _now().add(left),
      name: _workName(step),
      vibrate: model.alert.buzzes,
      sound: model.alert.playsSound,
      soundUri: model.alertSound,
    );
    if (!mounted) return;
    _alertArmed = armed;
  }

  Future<void> _onForeground() async {
    if (!mounted) return;
    final step = _step;
    final finished =
        !step.isRest &&
        step.timed &&
        _elapsedOf(step) >= Duration(seconds: step.target);
    if (finished && !step.buzzed && _alertArmed) {
      step.buzzed = true;
      _alertArmed = false;
    } else if (!finished) {
      unawaited(_armAlert());
    }
    _watchIdle();
  }

  int _idleTarget(_LiveStep step) {
    return idleTargetSeconds(
      resting: step.isRest,
      timed: step.timed,
      restSeconds: step.restSeconds,
      target: step.target,
    );
  }

  void _watchIdle() {
    if (!mounted || _steps.isEmpty) return;
    if (!MendingScope.of(context).idleTimeout) return;
    if (_finishing || _skipping || _askingIdle || _leaveOpen) return;
    if (_lifecycle != AppLifecycleState.resumed) return;
    final step = _step;
    final due = idlePromptAt(
      targetSeconds: _idleTarget(step),
      idleFrom: step.idleFrom,
    );
    if (_elapsedOf(step) < due) return;
    unawaited(_askIdle());
  }

  Future<void> _askIdle() async {
    if (_askingIdle || _finishing || !mounted) return;
    _askingIdle = true;
    if (widget.minimized) {
      widget.onExpand?.call();
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || _finishing) {
        _askingIdle = false;
        return;
      }
    }
    final still = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _StillExercisingDialog(now: _now),
    );
    _askingIdle = false;
    if (!mounted || _finishing) return;
    if (still == true) {
      _step.idleFrom = _elapsedOf(_step);
      return;
    }
    await _finish(_logged(through: _index));
  }

  Future<void> _finish(List<_LiveStep> logged) async {
    if (_finishing) return;
    _finishing = true;
    _ticker?.stop();
    if (logged.isEmpty) {
      if (mounted) _close(null);
      return;
    }
    final model = MendingScope.of(context);
    for (final step in logged) {
      await model.complete(
        movementId: step.movement!.id,
        sets: 1,
        reps: step.reps,
        setReps: [step.reps],
        side: step.playedSide,
        weight: step.weight,
      );
    }
    unawaited(_devices.showTimer(null));
    unawaited(_devices.clearHoldAlert());
    final last = logged.last;
    _close(
      SessionStepResult(
        movementId: last.movement!.id,
        movementName: last.movement!.name,
        setReps: [last.reps],
      ),
    );
  }

  void _close(SessionStepResult? result) {
    final hosted = widget.onClosed;
    if (hosted != null) {
      hosted(result);
      return;
    }
    Navigator.of(context).pop(result);
  }

  /// True when the run ended. Cancel leaves it open.
  Future<bool> confirmLeave() async {
    if (_askingIdle || _finishing) return false;
    _leaveOpen = true;
    final saving = _logged(through: _index);
    final choice = await showDialog<_Leave>(
      context: context,
      builder: (context) => _EndExerciseDialog(canSave: saving.isNotEmpty),
    );
    _leaveOpen = false;
    if (!mounted || choice == null || choice == _Leave.stay) return false;
    if (choice == _Leave.end) {
      _ticker?.stop();
      _close(null);
      return true;
    }
    await _finish(saving);
    return true;
  }

  Future<void> _confirmLeave() async {
    await confirmLeave();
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
    if (widget.minimized) return _pipView();
    final holdFinished = _holdFinished;
    final wash = _wash(context, holdFinished);
    final next = FilledButton(
      key: const Key('session-next'),
      onPressed: _skipping ? null : _onNext,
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
            appBar: AppBar(
              backgroundColor: wash,
              leading: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: CircleIconButton(
                  buttonKey: const Key('session-back'),
                  tooltip: 'Back',
                  icon: Icons.arrow_back,
                  onPressed: _confirmLeave,
                ),
              ),
              title: Text(_title, overflow: TextOverflow.ellipsis),
              actions: [
                if (widget.onMinimize != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: CircleIconButton(
                      buttonKey: const Key('session-minimize'),
                      tooltip: 'Minimize',
                      glyph: _PipMark(color: context.mending.ink),
                      outlined: false,
                      onPressed: widget.onMinimize,
                    ),
                  ),
              ],
            ),
            body: _resting ? _restView() : _setView(),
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
                                      onPressed: _skipping ? null : _onPrevious,
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(56),
                                      ).copyWith(enableFeedback: false),
                                      child: const Text('Previous'),
                                    ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              key: const Key('session-skip'),
                              onPressed: _skipping ? null : _onSkip,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: context.mending.ink,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                minimumSize: const Size(0, 56),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                textStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ).copyWith(enableFeedback: false),
                              child: const Text('Skip'),
                            ),
                            const SizedBox(width: 8),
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
          if (_visualLarge && !_resting) _visualCover(),
          if (_skipping)
            Positioned.fill(
              child: AbsorbPointer(child: _SkipCross(animation: _skipX)),
            ),
        ],
      ),
    );
  }

  @override
  void didUpdateWidget(SessionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minimized && !widget.minimized) {
      _pipControls = false;
      _cancelPipHide();
    }
  }

  /// Clip under an opaque clock bar. One tap shows pause and close.
  Widget _pipView() {
    final holdFinished = _holdFinished;
    final wash = _wash(context, holdFinished) ?? context.mending.surface;
    return Material(
      key: const Key('session-pip'),
      color: wash,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: context.mending.ink.withValues(alpha: paletteAlpha45),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pipBar(),
          GestureDetector(
            onTap: _onPipTap,
            child: AspectRatio(
              aspectRatio: 3 / 2,
              child: holdFinished ? _pipReadyClip() : _pipClip(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pipBar() {
    final ink = context.mending.ink;
    return GestureDetector(
      onTap: _onPipTap,
      child: ColoredBox(
        color: context.mending.surface,
        child: SizedBox(
          height: 40,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  child: _pipControls
                      ? CircleIconButton(
                          buttonKey: const Key('session-pip-pause'),
                          tooltip: _step.runningSince != null
                              ? 'Pause'
                              : 'Play',
                          icon: _step.runningSince != null
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          compact: true,
                          onPressed: () {
                            _cancelPipHide();
                            _toggleRun();
                          },
                        )
                      : null,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _clock(_elapsedOf(_step).inSeconds),
                    key: const Key('session-pip-clock'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 32,
                  child: _pipControls
                      ? CircleIconButton(
                          buttonKey: const Key('session-pip-close'),
                          tooltip: 'End exercise',
                          icon: Icons.close,
                          compact: true,
                          onPressed: () {
                            _cancelPipHide();
                            unawaited(_confirmLeave());
                          },
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Success border on the clip only, 10% of the clip's shorter side.
  Widget _pipReadyClip() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final shorter = width < height ? width : height;
        return Container(
          key: const Key('session-pip-clip-border'),
          decoration: BoxDecoration(
            border: Border.all(
              color: _look.background,
              width: shorter * 0.1,
            ),
          ),
          child: _pipClip(),
        );
      },
    );
  }

  Widget _pipClip() {
    if (_resting) return const _RestMark();
    final step = _step;
    final movement = step.movement!;
    final model = MendingScope.of(context);
    return MovementVisualView(
      key: _visualKey,
      visual: model.catalog.visualFor(movement.id),
      side: step.side ?? movement.sideForSet(step.setNumber),
      sessionClip: true,
      aspectRatio: 3 / 2,
      maxWidth: 240,
      onPictureTap: _onPipTap,
    );
  }

  void _onPipTap() {
    if (!_pipControls) {
      setState(() => _pipControls = true);
      _pipHide?.cancel();
      _pipHide = Timer(const Duration(seconds: 5), () {
        if (!mounted) return;
        setState(() => _pipControls = false);
      });
      return;
    }
    _cancelPipHide();
    widget.onExpand?.call();
  }

  void _cancelPipHide() {
    _pipHide?.cancel();
    _pipHide = null;
  }

  /// The exercise name, with a circuit step under it. "Set n of m" stays when
  /// this exercise has more than one set and no step name. The set line's
  /// height stays even when that line is blank.
  Widget _setHeading(_LiveStep current) {
    final movement = current.movement!;
    final set = current.setNumber;
    final step = movement.stepForSet(set);
    return _headingRow(
      title: movement.name,
      setLine: step == null && current.setCount > 1
          ? 'Set $set of ${current.setCount}'
          : null,
      below: [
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
    );
  }

  Widget _restHeading() => _headingRow(title: 'Rest');

  /// Title, then the reserved set line with the vibrate button on that line.
  Widget _headingRow({
    required String title,
    String? setLine,
    List<Widget> below = const [],
  }) {
    const vibrate = 48.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4 + vibrate),
          child: _sessionTitle(title),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 4 + vibrate),
                child: _setLineSlot(setLine),
              ),
              const Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: vibrate,
                child: OverflowBox(
                  alignment: Alignment.center,
                  minWidth: vibrate,
                  maxWidth: vibrate,
                  minHeight: vibrate,
                  maxHeight: vibrate,
                  child: _VibrateButton(),
                ),
              ),
            ],
          ),
        ),
        if (below.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 4 + vibrate),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: below,
            ),
          ),
      ],
    );
  }

  /// One line, unless a tap opened a name that would otherwise end in ....
  Widget _sessionTitle(String name) {
    final style = TextStyle(
      color: context.mending.ink,
      fontSize: 28,
      fontWeight: FontWeight.w800,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: name, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflowed = painter.didExceedMaxLines;
        painter.dispose();
        final title = Text(
          name,
          key: const Key('session-title'),
          maxLines: _titleOpen ? null : 1,
          overflow: _titleOpen ? TextOverflow.visible : TextOverflow.ellipsis,
          style: style,
        );
        if (!overflowed && !_titleOpen) return title;
        return GestureDetector(
          onTap: () => setState(() => _titleOpen = !_titleOpen),
          child: title,
        );
      },
    );
  }

  /// The set line, or a blank line of the same height.
  Widget _setLineSlot(String? text) {
    return Text(
      text ?? '',
      key: const Key('session-set-line'),
      style: TextStyle(
        color: context.mending.ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _setView() {
    final step = _step;
    final movement = step.movement!;
    final elapsed = _elapsedOf(step);
    final progress = !step.timed || step.target <= 0
        ? (step.timed && step.target <= 0 ? 1.0 : 0.0)
        : elapsed.inMilliseconds / (step.target * 1000);
    final clip = _visualLarge ? null : _sessionVisual(step, movement);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (_titleOpen) {
            return _openSetBody(
              step: step,
              elapsed: elapsed,
              progress: progress,
              clip: clip,
              body: constraints,
            );
          }
          return _closedSetBody(
            step: step,
            elapsed: elapsed,
            progress: progress,
            clip: clip,
          );
        },
      ),
    );
  }

  /// Fitted column. The timer and clip share leftover height, and the page
  /// does not scroll.
  Widget _closedSetBody({
    required _LiveStep step,
    required Duration elapsed,
    required double progress,
    required Widget? clip,
  }) {
    return Column(
      children: [
        _setHeading(step),
        const SizedBox(height: 20),
        Flexible(
          flex: 4,
          child: _timerWithNudges(
            elapsed: elapsed,
            progress: progress,
            canRemove: step.reps > 0,
            canAdd: step.reps < _countMax,
          ),
        ),
        const SizedBox(height: 12),
        _targetLabel(step),
        const SizedBox(height: 16),
        _clipSlot(clip),
      ],
    );
  }

  /// Same timer and clip sizes as the closed page, with the body scrolling.
  Widget _openSetBody({
    required _LiveStep step,
    required Duration elapsed,
    required double progress,
    required Widget? clip,
    required BoxConstraints body,
  }) {
    final slots = _closedSlotHeights(step, body);
    return SingleChildScrollView(
      key: const Key('session-body-scroll'),
      child: Column(
        children: [
          _setHeading(step),
          const SizedBox(height: 20),
          SizedBox(
            height: slots.timer,
            child: _timerWithNudges(
              elapsed: elapsed,
              progress: progress,
              canRemove: step.reps > 0,
              canAdd: step.reps < _countMax,
            ),
          ),
          const SizedBox(height: 12),
          _targetLabel(step),
          const SizedBox(height: 16),
          _clipSlot(clip, height: slots.clip),
        ],
      ),
    );
  }

  /// Timer and clip heights from a one-line title and the 4:5 flex split.
  ({double timer, double clip}) _closedSlotHeights(
    _LiveStep step,
    BoxConstraints body,
  ) {
    final heading = _closedHeadingHeight(step, body.maxWidth);
    final aim = step.timed ? _clock(step.reps) : '${step.reps}';
    final target = _textHeight(
      'Target $aim',
      TextStyle(
        color: context.mending.ink,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      body.maxWidth,
    );
    final remain = body.maxHeight - heading - 20 - 12 - target - 16;
    final room = remain < 0 ? 0.0 : remain;
    return (timer: room * 4 / 9, clip: room * 5 / 9);
  }

  /// Height of the heading while the title stays one line.
  double _closedHeadingHeight(_LiveStep step, double maxWidth) {
    const vibrate = 48.0;
    final textWidth = maxWidth - 4 - vibrate;
    final movement = step.movement!;
    final set = step.setNumber;
    final circuit = movement.stepForSet(set);
    var left = _textHeight(
      movement.name,
      TextStyle(
        color: context.mending.ink,
        fontSize: 28,
        fontWeight: FontWeight.w800,
      ),
      textWidth,
      maxLines: 1,
    );
    left += 4;
    left += _textHeight(
      circuit == null && step.setCount > 1
          ? 'Set $set of ${step.setCount}'
          : 'Set',
      TextStyle(
        color: context.mending.ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      textWidth,
    );
    if (circuit != null) {
      left += 4;
      left += _textHeight(
        circuit.name,
        TextStyle(
          color: context.mending.ink,
          fontSize: 22,
          fontWeight: FontWeight.w800,
        ),
        textWidth,
      );
      if (circuit.cue.isNotEmpty) {
        left += 8;
        left += _textHeight(
          circuit.cue,
          TextStyle(color: context.mending.ink, height: 1.4, fontSize: 16),
          textWidth,
        );
      }
    }
    return left;
  }

  double _textHeight(
    String text,
    TextStyle style,
    double maxWidth, {
    int? maxLines,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      maxLines: maxLines,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxWidth);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// The clip rectangle, sized from the space under the target.
  Widget _clipSlot(Widget? child, {double? height}) {
    final clip = LayoutBuilder(
      builder: (context, constraints) {
        const aspect = 3 / 2;
        final span = constraints.maxWidth;
        final cap = span < 600 ? span * 0.9 : (span * 0.36).clamp(240.0, 420.0);
        var width = cap;
        var clipHeight = width / aspect;
        if (constraints.maxHeight < clipHeight) {
          clipHeight = constraints.maxHeight;
          width = clipHeight * aspect;
        }
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: width, height: clipHeight, child: child),
        );
      },
    );
    if (height != null) {
      return SizedBox(height: height, width: double.infinity, child: clip);
    }
    return Expanded(flex: 5, child: clip);
  }

  /// The same clip, either in the page or enlarged over it.
  Widget _sessionVisual(_LiveStep step, MovementType movement) {
    final model = MendingScope.of(context);
    return MovementVisualView(
      key: _visualKey,
      visual: model.catalog.visualFor(movement.id),
      side: step.side ?? movement.sideForSet(step.setNumber),
      sessionClip: true,
      aspectRatio: 3 / 2,
      maxWidth: _visualLarge ? 720 : 480,
      showControls: _visualLarge,
      onPictureTap: () => setState(() => _visualLarge = !_visualLarge),
    );
  }

  Widget _visualCover() {
    final step = _step;
    final movement = step.movement!;
    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 180),
        builder: (context, t, child) {
          return ColoredBox(
            color: paletteSkipWash.withValues(
              alpha: paletteSkipWashMaxAlpha * t,
            ),
            child: GestureDetector(
              key: const Key('session-visual-cover'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _visualLarge = false),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 28,
                  ),
                  child: Transform.scale(scale: 0.88 + 0.12 * t, child: child),
                ),
              ),
            ),
          );
        },
        child: _sessionVisual(step, movement),
      ),
    );
  }

  Widget _targetLabel(_LiveStep step) {
    final aim = step.timed ? _clock(step.reps) : '${step.reps}';
    return _aimLabel('Target $aim', const Key('session-target'));
  }

  Widget _aimLabel(String text, Key key) {
    return Text(
      text,
      key: key,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: context.mending.ink,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }

  /// Minus and plus sit on the lower sides of the timer, clear of the ring.
  Widget _timerWithNudges({
    required Duration elapsed,
    required double progress,
    required bool canRemove,
    required bool canAdd,
    Key clockKey = const Key('set-elapsed'),
    Key removeKey = const Key('session-reps-remove'),
    Key addKey = const Key('session-reps-add'),
    VoidCallback? onRemove,
    VoidCallback? onAdd,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final span = constraints.maxWidth;
        final heightCap = constraints.maxHeight;
        final widthCap = span < 600
            ? span * 0.42
            : (span * 0.16).clamp(120.0, 180.0);
        // The ring is a 10px stroke centered on the circle edge.
        const ringOutside = 5.0;
        const ringGap = 8.0;

        double buttonFor(double diameter) {
          final wanted = diameter * 0.5;
          return wanted < 56 ? 56 : wanted;
        }

        double sideFor(double diameter) =>
            ringOutside + ringGap + buttonFor(diameter);

        double widthFor(double diameter) => diameter + sideFor(diameter) * 2;

        double heightFor(double diameter) {
          final button = buttonFor(diameter);
          final bottom = diameter * 0.62 + button;
          final wanted = diameter + button * 0.35;
          return bottom > wanted ? bottom : wanted;
        }

        var diameter = widthCap;
        if (span > 0 && widthFor(diameter) > span) {
          final scaled = (span - (ringOutside + ringGap) * 2) / 2;
          final floored = span - (ringOutside + ringGap + 56) * 2;
          diameter = buttonFor(scaled) > 56 ? scaled : floored;
        }
        if (heightCap.isFinite &&
            heightCap > 0 &&
            heightFor(diameter) > heightCap) {
          final half = (heightCap / 1.175);
          final floored = heightCap - 56;
          diameter = buttonFor(half) > 56 ? half : floored;
          if (span > 0 && widthFor(diameter) > span) {
            final scaled = (span - (ringOutside + ringGap) * 2) / 2;
            final wideFloor = span - (ringOutside + ringGap + 56) * 2;
            final fitted = buttonFor(scaled) > 56 ? scaled : wideFloor;
            if (fitted < diameter) diameter = fitted;
          }
        }
        if (diameter < 48) diameter = 48;
        final button = buttonFor(diameter);
        final width = widthFor(diameter);
        final nudgeTop = diameter * 0.62;
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width,
            height: heightFor(diameter),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: 0,
                  left: sideFor(diameter),
                  width: diameter,
                  height: diameter,
                  child: _timerCircle(
                    elapsed: elapsed,
                    progress: progress,
                    clockKey: clockKey,
                    forced: diameter,
                  ),
                ),
                Positioned(
                  left: 0,
                  top: nudgeTop,
                  child: _RoundIcon(
                    buttonKey: removeKey,
                    icon: Icons.remove,
                    size: button,
                    onPressed: canRemove
                        ? (onRemove ?? () => _changeCount(-1))
                        : null,
                  ),
                ),
                Positioned(
                  right: 0,
                  top: nudgeTop,
                  child: _RoundIcon(
                    buttonKey: addKey,
                    icon: Icons.add,
                    size: button,
                    onPressed: canAdd ? (onAdd ?? () => _changeCount(1)) : null,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _timerCircle({
    required Duration elapsed,
    required double progress,
    required Key clockKey,
    double? forced,
    double phoneShare = 0.55,
    double wideShare = 0.28,
    double wideMin = 180,
    double wideMax = 260,
  }) {
    final running = _step.runningSince != null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final span = constraints.maxWidth;
        final widthCap =
            forced ??
            (span < 600
                ? span * phoneShare
                : (span * wideShare).clamp(wideMin, wideMax));
        final heightCap = forced ?? constraints.maxHeight;
        final diameter = heightCap.isFinite && heightCap < widthCap
            ? heightCap
            : widthCap;
        const stroke = 10.0;
        // The ring is centered on the edge, so its inner lip is half a stroke in.
        final inner = stroke / 2;
        final ink = context.mending.ink;
        final label = _clock(elapsed.inSeconds);
        final minGap = (diameter * 0.035).clamp(4.0, 10.0);
        final clockFloor = (diameter * 0.30).clamp(22.0, 56.0);
        final minIcon = (diameter * 0.24).clamp(28.0, 56.0);
        final innerWidth = diameter - stroke;
        final innerBottom = diameter - inner;
        final needed = minIcon + minGap * 2;
        var clockSize = (diameter * 0.42).clamp(28.0, 72.0);

        TextPainter measure(double size) {
          return TextPainter(
            text: TextSpan(
              text: label,
              style: TextStyle(
                color: ink,
                fontSize: size,
                height: 1,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
        }

        var clock = measure(clockSize);
        if (clock.width > innerWidth && clock.width > 0) {
          clockSize *= innerWidth / clock.width;
          clock.dispose();
          clock = measure(clockSize);
        }
        var textHeight = clock.height;
        var textBottom = diameter / 2 + textHeight / 2;
        var band = innerBottom - textBottom;
        if (band < needed && clockSize > clockFloor) {
          final floor = measure(clockFloor);
          final target = textHeight - (needed - band) * 2;
          final nextHeight = target < floor.height ? floor.height : target;
          if (textHeight > 0) {
            clockSize *= nextHeight / textHeight;
          }
          floor.dispose();
          clock.dispose();
          clock = measure(clockSize);
          textHeight = clock.height;
          textBottom = diameter / 2 + textHeight / 2;
          band = innerBottom - textBottom;
        }
        clock.dispose();
        var iconBox = band - minGap * 2;
        if (iconBox < 0) iconBox = 0;
        final iconCap = diameter * 0.36;
        if (iconBox > iconCap) iconBox = iconCap;
        final gap = band <= iconBox ? 0.0 : (band - iconBox) / 2;
        final iconTop = textBottom + gap;
        return Align(
          alignment: Alignment.topCenter,
          widthFactor: 1,
          heightFactor: 1,
          child: SizedBox(
            width: diameter,
            height: diameter,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  strokeWidth: stroke,
                  color: context.mending.blue,
                  backgroundColor: context.mending.blue.withValues(
                    alpha: paletteWash,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(inner),
                  child: Tooltip(
                    message: running ? 'Pause' : 'Play',
                    child: Material(
                      type: MaterialType.transparency,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('session-pause'),
                        customBorder: const CircleBorder(),
                        onTap: _toggleRun,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: IgnorePointer(
                    child: Text(
                      label,
                      key: clockKey,
                      style: TextStyle(
                        color: ink,
                        fontSize: clockSize,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: iconTop,
                  left: 0,
                  right: 0,
                  height: iconBox,
                  child: IgnorePointer(
                    child: Center(
                      child: SizedBox(
                        key: const Key('session-pause-mark'),
                        width: iconBox,
                        height: iconBox,
                        child: Center(
                          child: Icon(
                            running
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: iconBox * 0.62,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _restView() {
    final step = _step;
    final elapsed = _elapsedOf(step);
    final progress = step.restSeconds == 0
        ? 0.0
        : elapsed.inMilliseconds / (step.restSeconds * 1000);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Column(
        children: [
          _restHeading(),
          const SizedBox(height: 20),
          Flexible(
            flex: 4,
            child: _timerWithNudges(
              elapsed: elapsed,
              progress: progress,
              canRemove: step.restSeconds > 0,
              canAdd:
                  step.restSeconds < routineSlotSecondsMax(step.restSeconds),
              clockKey: const Key('rest-elapsed'),
              removeKey: const Key('remove-rest'),
              addKey: const Key('add-rest'),
              onRemove: () => _changeRest(-holdStepSeconds),
              onAdd: () => _changeRest(holdStepSeconds),
            ),
          ),
          const SizedBox(height: 12),
          _aimLabel(
            'Target ${_clock(step.restSeconds)}',
            const Key('rest-target'),
          ),
          const SizedBox(height: 16),
          _clipSlot(const _RestMark()),
        ],
      ),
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

  static const _markEdge = 32.0;
  static const _markGap = 6.0;

  /// Set icons, plus a | for each rest that sits between exercises.
  List<int> _barStepIndexes() {
    final indexes = _indexesInRound(_step.round);
    final shown = <int>[];
    String? drawnSlot;
    int? drawnSet;
    for (final index in indexes) {
      final step = _steps[index];
      if (step.isRest) {
        if (_hiddenSetRest(index, indexes)) continue;
        shown.add(index);
        continue;
      }
      if (step.slotId == drawnSlot && step.setNumber == drawnSet) continue;
      drawnSlot = step.slotId;
      drawnSet = step.setNumber;
      shown.add(index);
    }
    return shown;
  }

  /// A rest between two sets of the same slot stays off the bar.
  bool _hiddenSetRest(int index, List<int> roundIndexes) {
    final before = _neighborExercise(index, roundIndexes, -1);
    final after = _neighborExercise(index, roundIndexes, 1);
    if (before == null || after == null) return false;
    return before.slotId != null && before.slotId == after.slotId;
  }

  _LiveStep? _neighborExercise(int index, List<int> roundIndexes, int dir) {
    final pos = roundIndexes.indexOf(index);
    if (pos < 0) return null;
    for (var n = pos + dir; n >= 0 && n < roundIndexes.length; n += dir) {
      final step = _steps[roundIndexes[n]];
      if (!step.isRest) return step;
    }
    return null;
  }

  /// True when this rest sits on the bar between two different exercises.
  bool _onGapRest() {
    if (!_step.isRest) return false;
    return !_hiddenSetRest(_index, _indexesInRound(_step.round));
  }

  /// The set icon that stays current through a rest between its own sets.
  /// A rest between exercises highlights that gap instead.
  int _highlightStep() {
    if (!_step.isRest) return _index;
    if (_onGapRest()) return _index;
    for (var i = _index - 1; i >= 0; i--) {
      if (_steps[i].round != _step.round) break;
      if (!_steps[i].isRest) return i;
    }
    for (var i = _index + 1; i < _steps.length; i++) {
      if (_steps[i].round != _step.round) break;
      if (!_steps[i].isRest) return i;
    }
    return _index;
  }

  int _firstSetIndex(_LiveStep step) {
    for (var i = 0; i < _steps.length; i++) {
      final other = _steps[i];
      if (other.round != step.round || other.isRest) continue;
      if (other.slotId == step.slotId && other.setNumber == step.setNumber) {
        return i;
      }
    }
    return 0;
  }

  _Mark _setPlace(_LiveStep mark) {
    final highlight = _steps[_highlightStep()];
    if (highlight.isRest) {
      return _firstSetIndex(mark) < _index ? _Mark.done : _Mark.ahead;
    }
    if (mark.slotId == highlight.slotId &&
        mark.setNumber == highlight.setNumber) {
      return _Mark.current;
    }
    if (_firstSetIndex(mark) < _firstSetIndex(highlight)) return _Mark.done;
    return _Mark.ahead;
  }

  _Mark _gapPlace(int index) {
    if (index == _index && _step.isRest) return _Mark.current;
    return index < _index ? _Mark.done : _Mark.ahead;
  }

  GlobalKey _setMarkKey(_LiveStep step) {
    final id = '${step.slotId ?? step.movement?.id}-${step.setNumber}';
    return _setMarkKeys.putIfAbsent(id, GlobalKey.new);
  }

  GlobalKey _gapMarkKey(int index) {
    return _gapMarkKeys.putIfAbsent(index, GlobalKey.new);
  }

  bool _roundMarksOverflow(double maxWidth) {
    final shown = _barStepIndexes();
    if (shown.length < 2) return false;
    final width = shown.length * _markEdge + (shown.length - 1) * _markGap;
    return width > maxWidth;
  }

  /// Leave the bar alone when the current mark is already on screen.
  /// Otherwise center it. Same-slot rest keeps the set that is already lit.
  void _snapMarksToCurrent() {
    if (!widget.routineRun || _steps.isEmpty) return;
    if (_step.isRest && !_onGapRest()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_marksScroll.hasClients) return;
      if (_step.isRest && !_onGapRest()) return;
      final target = _onGapRest()
          ? _gapMarkKey(_index).currentContext
          : _setMarkKey(_step).currentContext;
      if (target == null) return;
      if (_markFullyVisible(target)) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: 0.5,
          duration: Duration.zero,
        ),
      );
    });
  }

  /// True when [target] sits fully inside the icon bar's viewport.
  bool _markFullyVisible(BuildContext target) {
    final mark = target.findRenderObject();
    if (mark is! RenderBox || !mark.hasSize) return false;
    final viewport = RenderAbstractViewport.maybeOf(mark);
    if (viewport is! RenderBox) return false;
    final view = viewport as RenderBox;
    if (!view.hasSize) return false;
    final markRect = mark.localToGlobal(Offset.zero) & mark.size;
    final viewRect = view.localToGlobal(Offset.zero) & view.size;
    return markRect.left >= viewRect.left - 0.5 &&
        markRect.right <= viewRect.right + 0.5;
  }

  Widget _roundMarks() {
    final shown = _barStepIndexes();
    return SingleChildScrollView(
      key: const Key('session-round-marks'),
      controller: _marksScroll,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var n = 0; n < shown.length; n++) ...[
            if (n > 0) const SizedBox(width: _markGap),
            _barMark(shown[n]),
          ],
        ],
      ),
    );
  }

  Widget _barMark(int index) {
    final step = _steps[index];
    if (step.isRest) {
      return KeyedSubtree(
        key: _gapMarkKey(index),
        child: _StepMark(
          key: Key('session-rest-gap-$index'),
          step: step,
          place: _gapPlace(index),
        ),
      );
    }
    final place = _setPlace(step);
    return KeyedSubtree(
      key: _setMarkKey(step),
      child: _StepMark(
        key: Key('session-set-mark-${step.slotId}-${step.setNumber}'),
        step: step,
        place: place,
        resting: place == _Mark.current && _step.isRest && !_onGapRest(),
      ),
    );
  }
}

enum _Mark { done, current, ahead }

class _StepMark extends StatelessWidget {
  const _StepMark({
    super.key,
    required this.step,
    required this.place,
    this.resting = false,
  });

  final _LiveStep step;
  final _Mark place;
  final bool resting;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    const edge = 32.0;
    if (step.isRest) {
      final color = switch (place) {
        _Mark.done => ink,
        _Mark.current => context.mending.blue,
        _Mark.ahead => paletteAhead,
      };
      return SizedBox(
        width: edge,
        height: edge,
        child: Center(child: Container(width: 2, height: 20, color: color)),
      );
    }
    final movement = step.movement!;
    final model = MendingScope.of(context);
    final icon = BodyAreaIcon(
      area: effectiveArea(movement, model.findExercise(movement.id)),
      size: 22,
    );
    final picture = switch (place) {
      _Mark.done => ColorFiltered(
        colorFilter: ColorFilter.mode(
          context.mending.isDark ? ink : paletteBlack,
          BlendMode.srcIn,
        ),
        child: icon,
      ),
      _Mark.ahead => ColorFiltered(
        colorFilter: const ColorFilter.mode(paletteAhead, BlendMode.srcIn),
        child: icon,
      ),
      _Mark.current => icon,
    };
    return Container(
      width: edge,
      height: edge,
      alignment: Alignment.center,
      decoration: place == _Mark.current
          ? BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: context.mending.blue, width: 2),
            )
          : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(child: picture),
          if (resting)
            Positioned(
              top: -7,
              right: -7,
              child: Text(
                'R',
                key: const Key('session-set-rest-r'),
                style: TextStyle(
                  color: context.mending.blue,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Same rectangle as the exercise clip, with Rest filling the space.
class _RestMark extends StatelessWidget {
  const _RestMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      key: const Key('session-rest-mark'),
      child: FittedBox(
        fit: BoxFit.contain,
        child: Text(
          'Rest',
          style: TextStyle(
            color: context.mending.ink,
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w300,
          ),
        ),
      ),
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

class _StillExercisingDialog extends StatefulWidget {
  const _StillExercisingDialog({required this.now});

  final DateTime Function() now;

  @override
  State<_StillExercisingDialog> createState() => _StillExercisingDialogState();
}

class _StillExercisingDialogState extends State<_StillExercisingDialog>
    with SingleTickerProviderStateMixin {
  late final DateTime _opened = widget.now();
  Ticker? _ticker;
  var _closed = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      if (!mounted || _closed) return;
      if (_left <= 0) {
        _close(false);
        return;
      }
      setState(() {});
    })..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  int get _left => idleCountdownLeft(widget.now().difference(_opened));

  void _close(bool still) {
    if (_closed) return;
    _closed = true;
    _ticker?.stop();
    Navigator.of(context).pop(still);
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: context.mending.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Are you still exercising?',
                style: TextStyle(
                  color: ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '$_left',
                key: const Key('idle-countdown'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ink,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                key: const Key('idle-still'),
                onPressed: () => _close(true),
                style: stadiumOutline(ink),
                child: const Text('Still exercising'),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
                foregroundColor: paletteDiscard,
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

/// Cycles mute, vibrate, and vibrate with sound for the whole app.
class _VibrateButton extends StatelessWidget {
  const _VibrateButton();

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    return IconButton(
      key: const Key('session-vibrate'),
      tooltip: model.alert.label,
      onPressed: model.cycleAlert,
      icon: AlertMark(mode: model.alert),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.buttonKey,
    required this.icon,
    required this.onPressed,
    this.size = 32,
  });

  final Key buttonKey;
  final IconData icon;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final iconSize = size * 0.46;
    return IconButton(
      key: buttonKey,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: context.mending.ink,
        side: BorderSide(
          color: context.mending.ink.withValues(alpha: paletteAlpha45),
        ),
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
        fixedSize: Size.square(size),
        minimumSize: Size.square(size),
        maximumSize: Size.square(size),
        iconSize: iconSize,
      ),
      icon: Icon(icon, size: iconSize),
    );
  }
}

/// A large X that grows, then fades, while Skip moves on.
class _SkipCross extends StatelessWidget {
  const _SkipCross({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).shortestSide * 0.46;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        final grow = (t / 0.5).clamp(0.0, 1.0);
        final opacity = t < 0.5 ? 1.0 : (1 - (t - 0.5) / 0.5).clamp(0.0, 1.0);
        return Opacity(
          opacity: opacity,
          child: Center(
            child: Transform.scale(
              scale: 0.2 + 0.8 * grow,
              child: Icon(
                Icons.close_rounded,
                key: const Key('skip-mark'),
                size: size,
                color: context.mending.ink,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Small checks along the screen edge once the hold is finished.
class _EdgeChecks extends StatelessWidget {
  const _EdgeChecks({super.key});

  @override
  Widget build(BuildContext context) {
    final color = context.mending.isDark
        ? paletteDoneCheckDark
        : paletteDoneCheck;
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

/// Open box, an arrow in the upper left, and a smaller box in the lower right.
class _PipMark extends StatelessWidget {
  const _PipMark({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final edge = IconTheme.of(context).size ?? 24;
    return CustomPaint(
      size: Size.square(edge),
      painter: _PipMarkPainter(color),
    );
  }
}

class _PipMarkPainter extends CustomPainter {
  const _PipMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.08
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final inset = stroke.strokeWidth / 2;
    final box = Rect.fromLTWH(
      inset,
      inset,
      size.width - stroke.strokeWidth,
      size.height - stroke.strokeWidth,
    );
    final gap = box.width * 0.38;
    final outline = Path()
      ..moveTo(box.left, box.top + gap)
      ..lineTo(box.left, box.bottom)
      ..lineTo(box.right, box.bottom)
      ..lineTo(box.right, box.top)
      ..lineTo(box.left + gap, box.top);
    canvas.drawPath(outline, stroke);

    final tip = Offset(box.left + gap * 0.92, box.top + gap * 0.92);
    canvas.drawLine(
      Offset(box.left + gap * 0.12, box.top + gap * 0.12),
      tip,
      stroke,
    );
    canvas.drawLine(tip, Offset(tip.dx - gap * 0.38, tip.dy), stroke);
    canvas.drawLine(tip, Offset(tip.dx, tip.dy - gap * 0.38), stroke);

    canvas.drawRect(
      Rect.fromLTWH(
        box.left + box.width * 0.48,
        box.top + box.height * 0.48,
        box.width * 0.38,
        box.height * 0.38,
      ),
      stroke,
    );
  }

  @override
  bool shouldRepaint(_PipMarkPainter oldDelegate) => oldDelegate.color != color;
}
