import 'package:flutter/widgets.dart';

import '../domain/session_plan.dart';

/// Lets a routine editor start a run that stays above the tabs.
class SessionHost extends InheritedWidget {
  const SessionHost({
    super.key,
    required this.active,
    required this.playRoutine,
    required this.confirmEnd,
    required super.child,
  });

  /// A run is open, full screen or minimized.
  final bool active;

  /// Walks [steps] until the run ends. Celebration is the host's job.
  final Future<void> Function({
    required List<SessionPlanStep> steps,
    required String routineName,
    required String routineId,
  })
  playRoutine;

  /// True when there is no run, or the person ended it.
  final Future<bool> Function() confirmEnd;

  static SessionHost? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<SessionHost>();
  }

  static SessionHost of(BuildContext context) {
    final host = maybeOf(context);
    assert(host != null, 'SessionHost missing');
    return host!;
  }

  @override
  bool updateShouldNotify(SessionHost oldWidget) => active != oldWidget.active;
}
