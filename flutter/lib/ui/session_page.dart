import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../domain/effective.dart';
import '../domain/movement_type.dart';
import '../state/mending_scope.dart';
import 'celebration_page.dart';
import 'movement_visual_view.dart';
import 'theme.dart';

/// Walks through the sets. Each set records its own rep count. Rest waits
/// until you continue. Leaving can save the sets already done, or log nothing.
class SessionPage extends StatefulWidget {
  const SessionPage({
    super.key,
    required this.movement,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    required this.timed,
  });

  final MovementType movement;
  final int sets;
  final int reps;
  final int restSeconds;

  /// A hold in seconds. False counts reps, and the screen stays plain.
  final bool timed;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage>
    with SingleTickerProviderStateMixin {
  var _set = 1;
  late int _reps;
  DateTime? _setStartedAt;
  final _doneReps = <int>[];
  DateTime? _restStartedAt;
  DateTime? _restEndsAt;
  var _restBudgetSeconds = 0;
  Ticker? _ticker;
  var _finishing = false;

  bool get _resting => _restEndsAt != null;

  @override
  void initState() {
    super.initState();
    _reps = widget.reps;
    _ticker = createTicker((_) {
      if (mounted) setState(() {});
    })..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  DateTime _now() => MendingScope.of(context).now();

  Future<void> _done() async {
    if (_finishing) return;
    if (_reps <= 0) {
      await _finish(List.of(_doneReps));
      return;
    }
    final recorded = [..._doneReps, _reps];
    if (_set < widget.sets) {
      setState(() => _doneReps.add(_reps));
      if (widget.restSeconds == 0) {
        setState(() {
          _set++;
          _reps = widget.reps;
        });
        return;
      }
      _startRest();
      return;
    }
    await _finish(recorded);
  }

  void _startRest() {
    final now = _now();
    setState(() {
      _restStartedAt = now;
      _restBudgetSeconds = widget.restSeconds;
      _restEndsAt = now.add(Duration(seconds: widget.restSeconds));
    });
    if (_ticker?.isActive != true) _ticker?.start();
  }

  void _addRest() {
    setState(() {
      _restEndsAt = _restEndsAt?.add(const Duration(seconds: 30));
      _restBudgetSeconds += 30;
    });
  }

  void _nextSet() {
    setState(() {
      _restStartedAt = null;
      _restEndsAt = null;
      _setStartedAt = null;
      _set++;
      _reps = widget.reps;
    });
  }

  int get _countStep => widget.timed ? holdStepSeconds : 1;

  int get _countMax => widget.timed ? maxHoldSeconds : maxReps;

  /// The prescribed hold has elapsed, so this round can move on.
  bool get _holdFinished {
    if (!widget.timed || widget.reps <= 0) return false;
    return _setElapsed() >= Duration(seconds: widget.reps);
  }

  double get _wave {
    final seconds = _setElapsed().inMilliseconds / 1000;
    return (math.sin(seconds * math.pi / 1.6) + 1) / 2;
  }

  Duration _setElapsed() {
    _setStartedAt ??= _now();
    final elapsed = _now().difference(_setStartedAt!);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  Duration _remaining() {
    final end = _restEndsAt;
    if (end == null) return Duration.zero;
    final remaining = end.difference(_now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Duration _elapsed() {
    final start = _restStartedAt;
    if (start == null) return Duration.zero;
    final elapsed = _now().difference(start);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  /// Sets to keep if the session ends now. The set on screen counts when its
  /// stepper is above 0. A set already sent to rest is already recorded.
  List<int> _setsToSave() {
    if (_resting || _reps <= 0) return List.of(_doneReps);
    return [..._doneReps, _reps];
  }

  Future<void> _finish(List<int> setReps) async {
    if (_finishing) return;
    _finishing = true;
    _ticker?.stop();
    if (setReps.isEmpty) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final model = MendingScope.of(context);
    await model.complete(
      movementId: widget.movement.id,
      sets: setReps.length,
      reps: setReps.first,
      setReps: setReps,
    );
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      celebrationRoute(
        movementId: widget.movement.id,
        movementName: widget.movement.name,
        setReps: setReps,
      ),
    );
  }

  Future<void> _confirmLeave() async {
    final saving = _setsToSave();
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

  Color? _wash(BuildContext context, bool holdFinished) {
    if (!holdFinished) return null;
    final dark = context.mending.isDark;
    final cool = dark ? const Color(0xFF1A2C4A) : const Color(0xFFD9E6FF);
    final warm = dark ? const Color(0xFF163528) : const Color(0xFFD7F5E3);
    return Color.lerp(cool, warm, _wave);
  }

  Color? _doneColor(BuildContext context, bool holdFinished) {
    if (!holdFinished) return null;
    final ready = context.mending.isDark
        ? const Color(0xFF3DDC97)
        : const Color(0xFF1F9D55);
    return Color.lerp(context.mending.blue, ready, _wave);
  }

  @override
  Widget build(BuildContext context) {
    final resting = _resting;
    final restDone = resting && _remaining() == Duration.zero;
    final holdFinished = resting ? false : _holdFinished;
    final wash = _wash(context, holdFinished);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: wash,
            appBar: AppBar(
              backgroundColor: wash,
              title: Text(widget.movement.name),
            ),
            body: resting ? _restView() : _setView(context),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: resting
                    ? OutlinedButton(
                        onPressed: _nextSet,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        child: Text(restDone ? 'Next set' : 'Skip rest'),
                      )
                    : FilledButton(
                        key: const Key('set-done'),
                        onPressed: _done,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          backgroundColor: _doneColor(context, holdFinished),
                          foregroundColor: holdFinished ? Colors.white : null,
                          textStyle: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('Done'),
                      ),
              ),
            ),
          ),
          if (holdFinished)
            const Positioned.fill(
              child: IgnorePointer(
                child: _EdgeChecks(key: Key('set-ready')),
              ),
            ),
        ],
      ),
    );
  }

  /// Step name when this set is a circuit move. Otherwise "Set 1 of 2".
  Widget _setHeading(int set) {
    final step = widget.movement.stepForSet(set);
    final side = widget.movement.sideForSet(set);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          step?.name ?? 'Set $set of ${widget.sets}',
          style: TextStyle(
            color: context.mending.ink,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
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
    );
  }

  String _nextSetLabel(int set) {
    final step = widget.movement.stepForSet(set);
    if (step == null) return 'Next: set $set of ${widget.sets}';
    final side = widget.movement.sideForSet(set);
    if (side == null) return 'Next: ${step.name}';
    return 'Next: ${step.name}, ${side.toLowerCase()}';
  }

  Widget _setView(BuildContext context) {
    final model = MendingScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        _setHeading(_set),
        const SizedBox(height: 12),
        MovementVisualView(visual: model.catalog.visualFor(widget.movement.id)),
        const SizedBox(height: 16),
        Text(
          _clock(_setElapsed().inSeconds),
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
          widget.timed
              ? 'Hold ${restLabel(widget.reps)}'
              : (widget.reps == 1 ? 'Do 1 rep' : 'Do ${widget.reps} reps'),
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
              onPressed: _reps > 0
                  ? () => setState(
                      () => _reps = (_reps - _countStep).clamp(0, _countMax),
                    )
                  : null,
              icon: const Icon(Icons.remove),
            ),
            Text(
              widget.timed ? restLabel(_reps) : '$_reps',
              style: TextStyle(
                color: context.mending.ink,
                fontSize: 40,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            IconButton(
              key: const Key('session-reps-add'),
              onPressed: _reps < _countMax
                  ? () => setState(
                      () => _reps = (_reps + _countStep).clamp(0, _countMax),
                    )
                  : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }

  Widget _restView() {
    final remaining = _remaining();
    final seconds = (remaining.inMilliseconds / 1000).ceil();
    final progress = _restBudgetSeconds == 0
        ? 0.0
        : remaining.inMilliseconds / (_restBudgetSeconds * 1000);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Rest',
            style: TextStyle(
              color: context.mending.ink,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox.square(
            dimension: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  strokeWidth: 10,
                  color: context.mending.blue,
                  backgroundColor: context.mending.blue.withValues(alpha: 0.15),
                ),
                Center(
                  child: Text(
                    _clock(seconds),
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
          const SizedBox(height: 16),
          Text(
            _clock(_elapsed().inSeconds),
            key: const Key('rest-elapsed'),
            style: TextStyle(
              color: context.mending.ink.withValues(alpha: 0.4),
              fontSize: 22,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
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
          const SizedBox(height: 8),
          Text(
            _nextSetLabel(_set + 1),
            style: TextStyle(color: context.mending.ink, fontSize: 18),
          ),
        ],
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
            const SizedBox(height: 12),
            const Divider(height: 1),
            _DiscardSwipe(
              onDiscard: () => Navigator.of(context).pop(_Leave.end),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two swipes to the left throw the session away. One swipe only arms it.
class _DiscardSwipe extends StatefulWidget {
  const _DiscardSwipe({required this.onDiscard});

  final VoidCallback onDiscard;

  @override
  State<_DiscardSwipe> createState() => _DiscardSwipeState();
}

class _DiscardSwipeState extends State<_DiscardSwipe> {
  var _armed = false;
  var _dx = 0.0;

  void _end() {
    final traveled = _dx;
    setState(() => _dx = 0);
    if (traveled > 48) {
      setState(() => _armed = false);
      return;
    }
    if (traveled > -72) return;
    if (_armed) {
      widget.onDiscard();
      return;
    }
    setState(() => _armed = true);
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final pull = (-_dx).clamp(0.0, 80.0) / 80;
    final tint = Color.lerp(
      _armed
          ? const Color(0xFFE35D5D).withValues(alpha: 0.14)
          : Colors.transparent,
      const Color(0xFFE35D5D).withValues(alpha: 0.28),
      pull,
    );
    return GestureDetector(
      key: const Key('session-discard'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (details) {
        setState(() => _dx += details.delta.dx);
      },
      onHorizontalDragEnd: (_) => _end(),
      onHorizontalDragCancel: () => setState(() => _dx = 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Row(
            children: [
              Icon(
                Icons.delete_outline_rounded,
                color: _armed ? const Color(0xFFC43B3B) : ink,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Discard',
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      _armed
                          ? 'Swipe left again to throw this away'
                          : 'Swipe left twice',
                      style: TextStyle(
                        color: ink.withValues(alpha: 0.72),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
