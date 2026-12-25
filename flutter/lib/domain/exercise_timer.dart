/// What the phone can show for the exercise timer.
class TimerCapabilities {
  const TimerCapabilities({
    required this.available,
    required this.notificationsAllowed,
    required this.canPromote,
  });

  static const unsupported = TimerCapabilities(
    available: false,
    notificationsAllowed: false,
    canPromote: false,
  );

  /// This phone can show a notification timer. iPhone cannot.
  final bool available;

  final bool notificationsAllowed;

  /// The status bar can show the counting chip.
  final bool canPromote;
}

/// One interval on the phone timer. [endsAt] is null when the interval has no
/// length, such as a rep set. A rep set keeps counting with no check. A timed
/// hold or a rest has an end, and the phone shows a check once that time has
/// passed. The elapsed time keeps counting after that.
class PhoneTimer {
  const PhoneTimer({
    required this.name,
    required this.label,
    required this.startedAt,
    required this.endsAt,
    required this.lockScreen,
    required this.statusBar,
  });

  final String name;
  final String label;
  final DateTime startedAt;
  final DateTime? endsAt;
  final bool lockScreen;
  final bool statusBar;
}

/// The timer for the interval on screen, or null when the phone should clear it.
PhoneTimer? phoneTimer({
  required bool enabled,
  required String name,
  required bool resting,
  required bool timed,
  required int seconds,
  required DateTime? setStartedAt,
  required DateTime? restStartedAt,
  required DateTime? restEndsAt,
  required bool lockScreen,
  required bool statusBar,
}) {
  if (!enabled) return null;
  if (resting) {
    final start = restStartedAt;
    if (start == null) return null;
    return PhoneTimer(
      name: name,
      label: 'Rest',
      startedAt: start,
      endsAt: restEndsAt,
      lockScreen: lockScreen,
      statusBar: statusBar,
    );
  }
  final start = setStartedAt;
  if (start == null) return null;
  return PhoneTimer(
    name: name,
    label: timed ? 'Exercising' : 'Set',
    startedAt: start,
    endsAt: timed ? start.add(Duration(seconds: seconds)) : null,
    lockScreen: lockScreen,
    statusBar: statusBar,
  );
}

/// Where this phone will show the time, for the Notifications page.
String timerPlacement({
  required bool enabled,
  required bool notificationsAllowed,
  required bool canPromote,
  required bool lockScreen,
  required bool statusBar,
}) {
  if (!enabled) return 'The exercise timer stays in the app.';
  if (!notificationsAllowed) {
    return 'Android asks to show notifications the first time an exercise starts.';
  }
  final status = canPromote && statusBar;
  if (status && lockScreen) {
    return 'The time shows in the status bar, on the Lock Screen, and in the notification panel.';
  }
  if (status) {
    return 'The time shows in the status bar and in the notification panel.';
  }
  if (lockScreen) {
    return 'The time shows on the Lock Screen and in the notification panel.';
  }
  return 'The time shows in the notification panel.';
}
