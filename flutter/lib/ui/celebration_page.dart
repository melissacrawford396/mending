import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/completion.dart';
import '../domain/effective.dart';
import '../state/mending_scope.dart';
import 'theme.dart';
import 'working_page.dart';

/// A short "you did it" after a session. It returns after five seconds,
/// or sooner from Back to list.
class CelebrationPage extends StatefulWidget {
  const CelebrationPage({
    super.key,
    required this.movementId,
    required this.movementName,
    required this.setReps,
    this.summary,
    this.returnHome = true,
  });

  final String movementId;
  final String movementName;
  final List<int> setReps;

  /// Replaces the sets-and-reps line when the session was a routine.
  final String? summary;

  /// Pops back to the starred list, or Home when that list is not open, and
  /// plays the arrival there. A routine celebration also closes the editor,
  /// so it lands on the screen that opened the routine.
  final bool returnHome;

  @override
  State<CelebrationPage> createState() => _CelebrationPageState();
}

class _CelebrationPageState extends State<CelebrationPage>
    with TickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..forward();
  late final _return = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..forward();
  var _left = false;

  @override
  void initState() {
    super.initState();
    _return.addStatusListener((status) {
      if (status == AnimationStatus.completed) _back();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _return.dispose();
    super.dispose();
  }

  void _back() {
    if (_left || !mounted) return;
    _left = true;
    _return.stop();
    if (!widget.returnHome) {
      final navigator = Navigator.of(context);
      navigator.pop();
      if (navigator.canPop()) navigator.pop();
      return;
    }
    final model = MendingScope.of(context);
    final navigator = Navigator.of(context);
    Route<dynamic>? landed;
    navigator.popUntil((route) {
      final stay = route.isFirst || route.settings.name == starredRouteName;
      if (stay) landed = route;
      return stay;
    });
    if (landed?.settings.name == starredRouteName) {
      model.showArrival(widget.movementId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pop = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.6, curve: Curves.elasticOut),
    );
    final fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.3, 0.8, curve: Curves.easeOut),
    );
    final model = MendingScope.of(context);
    final movement = model.catalog.find(widget.movementId);
    final timed = movement == null
        ? false
        : effectiveTimed(movement, model.findExercise(widget.movementId));
    final summary =
        widget.summary ?? setsRepsLabel(widget.setReps, seconds: timed);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 220,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: _controller,
                            builder: (context, _) => CustomPaint(
                              size: const Size.square(220),
                              painter: _BurstPainter(
                                _controller.value,
                                context.mending.blue,
                              ),
                            ),
                          ),
                          ScaleTransition(
                            scale: pop,
                            child: Icon(
                              Icons.check_circle_rounded,
                              size: 120,
                              color: context.mending.blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FadeTransition(
                      opacity: fade,
                      child: Column(
                        children: [
                          Text(
                            '${widget.movementName} done',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.mending.ink,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            summary,
                            style: TextStyle(
                              color: context.mending.ink.withValues(
                                alpha: 0.72,
                              ),
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 28),
                          FilledButton(
                            onPressed: _back,
                            child: const Text('Back to list'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: SizedBox.square(
                    dimension: 28,
                    child: AnimatedBuilder(
                      animation: _return,
                      builder: (context, _) => CircularProgressIndicator(
                        value: 1 - _return.value,
                        strokeWidth: 3,
                        backgroundColor: const Color(0xFFB7BEC9),
                        color: context.mending.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dots that fly out from the center and fade.
class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.blue);

  final double t;
  final Color blue;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final travel = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0);
    const count = 12;
    for (var i = 0; i < count; i++) {
      final angle = i * 2 * math.pi / count;
      final distance = 60 + 45 * travel;
      final color = (i.isEven ? blue : const Color(0xFFFFB020)).withValues(
        alpha: fade,
      );
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * distance,
        6 * (1 - 0.5 * travel),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t || old.blue != blue;
}

/// Fade into the celebration. Back to list returns to the starred list.
Route<void> celebrationRoute({
  required String movementId,
  required String movementName,
  required List<int> setReps,
  String? summary,
  bool returnHome = true,
}) {
  return PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => CelebrationPage(
      movementId: movementId,
      movementName: movementName,
      setReps: setReps,
      summary: summary,
      returnHome: returnHome,
    ),
    transitionsBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}
