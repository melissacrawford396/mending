import 'dart:io';

import 'package:flutter/services.dart';

import '../domain/alert_mode.dart';
import '../domain/exercise_timer.dart';

const _channel = MethodChannel('app.mending/exercise_timer');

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

/// Shows [timer], or clears it when [timer] is null.
///
/// Returns true when the person denied notifications, so the switch can turn
/// off. Missing support and other failures return false and change nothing.
/// Tests replace this.
Future<bool> Function(PhoneTimer? timer) showExerciseTimer = _showExerciseTimer;

var _ticket = 0;

Future<bool> _showExerciseTimer(PhoneTimer? timer) async {
  final ticket = ++_ticket;
  if (!Platform.isAndroid) return false;
  try {
    if (timer == null) {
      await _channel.invokeMethod<void>('stop');
      return false;
    }
    final caps = await exerciseTimerCapabilities();
    if (ticket != _ticket || !caps.available) return false;
    if (!caps.notificationsAllowed) {
      final granted =
          await _channel.invokeMethod<bool>('requestPermission') ?? false;
      if (!granted) return true;
      if (ticket != _ticket) return false;
    }
    await _channel.invokeMethod<void>('start', {
      'name': timer.name,
      'label': timer.label,
      'startedAt': timer.startedAt.millisecondsSinceEpoch,
      'endsAt': timer.endsAt?.millisecondsSinceEpoch,
      'lockScreen': timer.lockScreen,
      'statusBar': timer.statusBar,
    });
    return false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

Future<TimerCapabilities> exerciseTimerCapabilities() async {
  if (!Platform.isAndroid) return TimerCapabilities.unsupported;
  try {
    final raw = await _channel.invokeMapMethod<String, Object?>('capabilities');
    if (raw == null) return TimerCapabilities.unsupported;
    return TimerCapabilities(
      available: raw['available'] == true,
      notificationsAllowed: raw['notificationsAllowed'] == true,
      canPromote: raw['canPromote'] == true,
    );
  } on MissingPluginException {
    return TimerCapabilities.unsupported;
  } on PlatformException {
    return TimerCapabilities.unsupported;
  }
}

/// Asks for notification permission. True when it is already granted or the
/// person allows it. False on iPhone, on a denial, or when the call fails.
Future<bool> requestExerciseTimerPermission() async {
  if (!Platform.isAndroid) return false;
  try {
    final caps = await exerciseTimerCapabilities();
    if (!caps.available) return false;
    if (caps.notificationsAllowed) return true;
    return await _channel.invokeMethod<bool>('requestPermission') ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

Future<void> stopExerciseTimer() async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod<void>('stop');
  } on MissingPluginException {
    return;
  } on PlatformException {
    return;
  }
}

Future<void> applyExerciseTimerSurfaces({
  required bool lockScreen,
  required bool statusBar,
}) async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod<void>('surfaces', {
      'lockScreen': lockScreen,
      'statusBar': statusBar,
    });
  } on MissingPluginException {
    return;
  } on PlatformException {
    return;
  }
}

/// Asks the phone to chime and vibrate at [endsAt], even if Mending is away.
///
/// Returns false when the phone will not deliver it, so the app can buzz
/// again when it comes back.
Future<bool> Function({
  required DateTime endsAt,
  required String name,
  required bool vibrate,
  required bool sound,
  required String soundUri,
})
scheduleHoldAlert = _scheduleHoldAlert;

Future<void> Function() cancelHoldAlert = _cancelHoldAlert;

Future<bool> _scheduleHoldAlert({
  required DateTime endsAt,
  required String name,
  required bool vibrate,
  required bool sound,
  required String soundUri,
}) async {
  try {
    return await _channel.invokeMethod<bool>('scheduleHoldAlert', {
          'endsAt': endsAt.millisecondsSinceEpoch,
          'name': name,
          'vibrate': vibrate,
          'sound': sound,
          'soundUri': soundUri,
        }) ??
        false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

Future<void> _cancelHoldAlert() async {
  try {
    await _channel.invokeMethod<void>('cancelHoldAlert');
  } on MissingPluginException {
    return;
  } on PlatformException {
    return;
  }
}

const defaultAlertSound = AlertSound(uri: '', title: 'Default');

/// Notification sounds already on this phone. The first is the default.
Future<List<AlertSound>> listAlertSounds() async {
  if (!Platform.isAndroid && !Platform.isIOS) return const [defaultAlertSound];
  try {
    final raw = await _channel.invokeListMethod<dynamic>('listAlertSounds');
    final sounds = <AlertSound>[
      for (final item in raw ?? const <dynamic>[])
        if (item is Map)
          AlertSound(
            uri: item['uri'] as String? ?? '',
            title: item['title'] as String? ?? 'Default',
          ),
    ];
    if (sounds.isEmpty || sounds.first.uri.isNotEmpty) {
      return [
        defaultAlertSound,
        ...sounds.where((sound) => sound.uri.isNotEmpty),
      ];
    }
    return sounds;
  } on MissingPluginException {
    return const [defaultAlertSound];
  } on PlatformException {
    return const [defaultAlertSound];
  }
}

/// Plays [uri], or the phone's default notification sound when [uri] is empty.
/// Tests replace this.
Future<void> Function(String uri) playAlertSound = _playAlertSound;

Future<void> Function() stopAlertSound = _stopAlertSound;

Future<void> _playAlertSound(String uri) async {
  if (!Platform.isAndroid && !Platform.isIOS) return;
  try {
    await _channel.invokeMethod<void>('playAlertSound', {'uri': uri});
  } on MissingPluginException {
    return;
  } on PlatformException {
    return;
  }
}

Future<void> _stopAlertSound() async {
  if (!Platform.isAndroid && !Platform.isIOS) return;
  try {
    await _channel.invokeMethod<void>('stopAlertSound');
  } on MissingPluginException {
    return;
  } on PlatformException {
    return;
  }
}

Future<void> openExerciseTimerSettings() async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod<void>('openSettings');
  } on MissingPluginException {
    return;
  } on PlatformException {
    return;
  }
}
